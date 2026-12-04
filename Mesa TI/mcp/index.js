#!/usr/bin/env node
// =====================================================================
//  Servidor MCP de la mesa de ayuda de TI · Logística Pacífico S.A.S.
//
//  Expone 6 herramientas para que Claude Desktop consulte y gestione los
//  tickets que viven en Supabase (PostgreSQL):
//    consulta:  listar_tickets, consultar_ticket, resumen_tiempos, buscar_solucion
//    modifica:  actualizar_estado, crear_ticket
//
//  La lógica del negocio está en la base (funciones SQL de datos/01_esquema.sql).
//  Este servidor solo valida la entrada (zod), llama esas funciones con
//  consultas parametrizadas y devuelve mensajes claros.
//
//  Ojo: el protocolo MCP viaja por stdout. Nunca usar console.log aquí;
//  para depurar se usa console.error (sale por stderr).
// =====================================================================

import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js';
import { z } from 'zod';
import pg from 'pg';
import { existsSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

// ---------------------------------------------------------------------
// 1. Configuración: el .env se busca con ruta absoluta, junto a este archivo,
//    porque Claude Desktop arranca el servidor desde otra carpeta.
// ---------------------------------------------------------------------
const CARPETA = dirname(fileURLToPath(import.meta.url));
const RUTA_ENV = join(CARPETA, '.env');
if (existsSync(RUTA_ENV)) process.loadEnvFile(RUTA_ENV);

if (!process.env.DATABASE_URL) {
  console.error(`[mesa-ti] Falta DATABASE_URL. Crea ${RUTA_ENV} a partir de .env.example.`);
  process.exit(1);
}

// Supabase exige SSL. Con DATABASE_CA (ruta al certificado raíz que se descarga en
// Supabase → Database Settings → SSL Configuration) se verifica el servidor; sin él la conexión
// va cifrada pero sin verificar el certificado. DATABASE_SSL=false solo para pruebas locales.
function configurarSsl() {
  if (process.env.DATABASE_SSL === 'false') return false;
  const ca = process.env.DATABASE_CA && join(CARPETA, process.env.DATABASE_CA);
  if (ca && existsSync(ca)) return { ca: readFileSync(ca, 'utf8'), rejectUnauthorized: true };
  console.error('[mesa-ti] Aviso: sin DATABASE_CA, el certificado de la base no se verifica (ver README).');
  return { rejectUnauthorized: false };
}

const db = new pg.Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: configurarSsl(),
  max: Number(process.env.DB_POOL_MAX) || 3,
  connectionTimeoutMillis: 10_000,
  idleTimeoutMillis: 30_000,
});
db.on('error', (e) => console.error('[mesa-ti] Error de conexión con la base:', e.message));

// ---------------------------------------------------------------------
// 2. Utilidades
// ---------------------------------------------------------------------
const ESTADOS = ['abierto', 'en_curso', 'en_espera', 'resuelto', 'cerrado'];
const PRIORIDADES = ['alta', 'media', 'baja'];
const CATEGORIAS = ['hardware', 'software', 'red', 'accesos', 'otro'];

// Oculta claves que un usuario haya escrito en su solicitud ("mi clave es 1234").
// Misma regla que usa el agente (seguridad/matriz_exposicion.md).
const sinClaves = (campo) =>
  `regexp_replace(${campo}, '\\m(contrase[ñn]a|clave|password|pin)(\\s*(es|era|:|=)\\s*)\\S+', '\\1\\2[OCULTO]', 'gi')`;

const fecha = (campo) => `to_char(${campo} at time zone 'America/Bogota', 'DD/MM/YYYY HH24:MI')`;

// Acepta "TI-0004", "ti-4", "TI4" o "4" y lo deja como lo guarda la base: "TI-0004".
const esquemaRadicado = z
  .string()
  .trim()
  .regex(/^(TI-?)?\d{1,6}$/i, 'El radicado tiene la forma TI-0001')
  .describe('Radicado del ticket, por ejemplo TI-0004');

function normalizarRadicado(radicado) {
  const numero = Number(radicado.replace(/\D/g, ''));
  return 'TI-' + (numero < 10000 ? String(numero).padStart(4, '0') : String(numero));
}

const respuesta = (datos) => ({
  content: [{ type: 'text', text: typeof datos === 'string' ? datos : JSON.stringify(datos, null, 2) }],
});
const fallo = (mensaje) => ({ content: [{ type: 'text', text: mensaje }], isError: true });

// Traduce los errores de la base a mensajes que Claude pueda explicar al usuario.
function mensajeDeError(e) {
  if (e.code === 'P0001') return e.message; // raise exception de nuestras funciones SQL (reglas del caso)
  if (e.code === '23514') return 'El dato no cumple las reglas de la base de datos (revisa el formato).';
  if (e.code === '23503') return 'El dato hace referencia a algo que no existe en la base.';
  console.error('[mesa-ti] Error inesperado:', e);
  return 'No se pudo completar la operación en la base de datos de la mesa de ayuda. Intenta de nuevo en un momento.';
}

// Envuelve cada herramienta: cualquier error se devuelve controlado, con isError.
const seguro = (fn) => async (args) => {
  try {
    return await fn(args);
  } catch (e) {
    return fallo(mensajeDeError(e));
  }
};

// ---------------------------------------------------------------------
// 3. Servidor y herramientas
// ---------------------------------------------------------------------
const server = new McpServer({ name: 'mesa-ti', version: '1.0.0' });

// 3.1 listar_tickets (consulta)
server.registerTool(
  'listar_tickets',
  {
    title: 'Listar tickets',
    description:
      'Lista tickets de la mesa de ayuda de TI con filtros opcionales. Úsala para preguntas como ' +
      '«¿qué tickets de alta prioridad están por vencer?» (solo_por_vencer = true, prioridad = alta), ' +
      '«¿qué tickets abiertos hay de red?» o «¿cuáles están en curso?». ' +
      'Devuelve radicado, solicitante, categoría, prioridad, estado, técnico, fecha límite y si va en tiempo.',
    inputSchema: {
      estado: z
        .enum([...ESTADOS, 'pendientes'])
        .optional()
        .describe('Filtra por estado. "pendientes" = abierto, en_curso o en_espera'),
      prioridad: z.enum(PRIORIDADES).optional().describe('Filtra por prioridad'),
      categoria: z.enum(CATEGORIAS).optional().describe('Filtra por categoría'),
      solo_por_vencer: z
        .boolean()
        .optional()
        .describe(
          'true = solo tickets sin resolver que están por vencer o ya vencidos ' +
            '(alta: falta 1 h o menos; media: 4 h; baja: 12 h)'
        ),
      limite: z.number().int().min(1).max(50).optional().describe('Máximo de tickets a devolver (por defecto 20)'),
    },
    annotations: { readOnlyHint: true },
  },
  seguro(async ({ estado, prioridad, categoria, solo_por_vencer, limite = 20 }) => {
    const filtros = [];
    const params = [];
    const agregar = (condicion, valor) => {
      params.push(valor);
      filtros.push(condicion.replace('?', `$${params.length}`));
    };
    if (prioridad) agregar('prioridad = ?', prioridad);
    if (categoria) agregar('categoria = ?', categoria);
    if (estado === 'pendientes') filtros.push(`estado in ('abierto','en_curso','en_espera')`);
    else if (estado) agregar('estado = ?', estado);
    const where = filtros.length ? `where ${filtros.join(' and ')}` : '';
    params.push(limite);

    let sql;
    if (solo_por_vencer) {
      sql = `select radicado, solicitante, categoria, prioridad, estado, tecnico_nombre,
                    fecha_limite_texto as fecha_limite, minutos_restantes,
                    case when vencido then 'vencido' else 'por vencer' end as situacion
             from v_tickets_por_vencer ${where}
             order by fecha_limite
             limit $${params.length}`;
    } else {
      sql = `select radicado, ${fecha('fecha_creacion')} as creado, solicitante, area, categoria, prioridad,
                    estado, escalado, tecnico_nombre, ${fecha('fecha_limite')} as fecha_limite, estado_tiempo,
                    left(${sinClaves('coalesce(asunto, descripcion)')}, 80) as resumen
             from v_tickets_detalle ${where}
             order by fecha_creacion desc
             limit $${params.length}`;
    }
    const { rows } = await db.query(sql, params);
    if (!rows.length) return respuesta('No hay tickets que cumplan esos filtros.');
    return respuesta({ total: rows.length, tickets: rows });
  })
);

// 3.2 consultar_ticket (consulta)
server.registerTool(
  'consultar_ticket',
  {
    title: 'Consultar un ticket',
    description:
      'Devuelve el detalle de un ticket: descripción, estado, prioridad, técnico asignado, fecha límite, ' +
      'si va en tiempo, si se escaló y por qué, la solución automática si la hubo y el historial de cambios. ' +
      'Úsala cuando pregunten por un radicado, por ejemplo «¿en qué va el ticket TI-0003?».',
    inputSchema: { radicado: esquemaRadicado },
    annotations: { readOnlyHint: true },
  },
  seguro(async ({ radicado }) => {
    const r = normalizarRadicado(radicado);
    const { rows } = await db.query(
      `select d.radicado, ${fecha('d.fecha_creacion')} as creado, d.solicitante, d.correo_solicitante, d.area,
              d.canal, d.asunto, ${sinClaves('d.descripcion')} as descripcion, d.categoria, d.prioridad,
              d.estado, d.escalado, d.motivo_escalamiento, d.resuelto_con_kb, b.titulo as solucion_aplicada,
              d.tecnico_nombre, d.tecnico_correo, ${fecha('d.fecha_limite')} as fecha_limite,
              ${fecha('d.fecha_primera_respuesta')} as primera_respuesta,
              ${fecha('d.fecha_resolucion')} as resuelto_en, d.estado_tiempo, d.id
       from v_tickets_detalle d
       join tickets t on t.id = d.id
       left join base_conocimiento b on b.id = t.id_solucion
       where d.radicado = $1`,
      [r]
    );
    if (!rows.length) return fallo(`No existe el ticket ${r}.`);
    const { id, ...ticket } = rows[0];
    const historial = await db.query(
      `select ${fecha('fecha')} as fecha, estado_anterior, estado_nuevo, nullif(nota, '') as nota, autor
       from historial_ticket where id_ticket = $1 order by fecha, id`,
      [id]
    );
    return respuesta({ ...ticket, historial: historial.rows });
  })
);

// 3.3 actualizar_estado (modifica)
server.registerTool(
  'actualizar_estado',
  {
    title: 'Cambiar el estado de un ticket',
    description:
      'Cambia el estado de un ticket y deja la nota en el historial (autor: claude). ' +
      'Estados: abierto, en_curso, en_espera, resuelto, cerrado. ' +
      'Regla del caso: un ticket de prioridad ALTA no se puede cerrar desde aquí; solo lo cierra un técnico. ' +
      'Si la base rechaza el cambio, explícale al usuario el motivo que devuelve la herramienta.',
    inputSchema: {
      radicado: esquemaRadicado,
      estado: z.enum(ESTADOS).describe('Estado nuevo'),
      nota: z.string().trim().max(500).optional().describe('Nota corta que queda en el historial, por ejemplo «instalando Zoom»'),
    },
    annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: true },
  },
  seguro(async ({ radicado, estado, nota }) => {
    const r = normalizarRadicado(radicado);
    const { rows } = await db.query(
      'select radicado, estado_anterior, estado_nuevo, prioridad from actualizar_estado($1, $2, $3, $4)',
      [r, estado, nota || null, 'claude']
    );
    const c = rows[0];
    if (c.estado_anterior === c.estado_nuevo) return respuesta(`El ticket ${c.radicado} ya estaba en estado «${c.estado_nuevo}». No se cambió nada.`);
    return respuesta({
      mensaje: `Listo: el ticket ${c.radicado} pasó de «${c.estado_anterior}» a «${c.estado_nuevo}».`,
      ...c,
      nota: nota || null,
    });
  })
);

// 3.4 resumen_tiempos (consulta)
server.registerTool(
  'resumen_tiempos',
  {
    title: 'Resumen de tiempos e indicadores',
    description:
      'Devuelve los indicadores de la mesa de ayuda: tiempo promedio de primera respuesta, porcentaje de ' +
      'tickets atendidos a tiempo (general y por prioridad), tickets por categoría, porcentaje resuelto con ' +
      'la base de conocimiento, y cuántos tickets están por vencer o vencidos por prioridad. ' +
      'Úsala para preguntas como «¿cómo vamos con los tiempos?» o «dame los indicadores».',
    annotations: { readOnlyHint: true },
  },
  seguro(async () => {
    const [general, cumplimiento, primeraRespuesta, porCategoria, porVencer] = await Promise.all([
      db.query('select * from v_indicadores'),
      db.query('select * from v_ind_cumplimiento order by prioridad'),
      db.query('select * from v_ind_primera_respuesta order by prioridad'),
      db.query('select * from v_ind_por_categoria'),
      db.query(`select prioridad,
                       count(*) filter (where not vencido)::int as por_vencer,
                       count(*) filter (where vencido)::int     as vencidos
                from v_tickets_por_vencer group by prioridad order by prioridad`),
    ]);
    return respuesta({
      resumen: general.rows[0],
      cumplimiento_por_prioridad: cumplimiento.rows,
      primera_respuesta_horas: primeraRespuesta.rows,
      tickets_por_categoria: porCategoria.rows,
      por_vencer_y_vencidos: porVencer.rows,
    });
  })
);

// 3.5 buscar_solucion (consulta)
server.registerTool(
  'buscar_solucion',
  {
    title: 'Buscar en la base de conocimiento',
    description:
      'Busca en la base de conocimiento de TI las 3 soluciones que más se parecen a un problema y devuelve ' +
      'sus pasos. Úsala cuando pregunten cómo resolver algo, por ejemplo «la impresora no imprime».',
    inputSchema: {
      texto: z.string().trim().min(3).max(500).describe('El problema descrito en palabras simples'),
    },
    annotations: { readOnlyHint: true },
  },
  seguro(async ({ texto }) => {
    const { rows } = await db.query('select id, categoria, titulo, pasos, coincidencias from buscar_solucion($1)', [texto]);
    if (!rows.length) return respuesta('No hay soluciones conocidas para ese problema. Conviene crear un ticket para que lo vea un técnico.');
    return respuesta({ soluciones: rows });
  })
);

// 3.6 crear_ticket (modifica)
server.registerTool(
  'crear_ticket',
  {
    title: 'Crear un ticket',
    description:
      'Registra una solicitud nueva en la mesa de ayuda (canal: claude) y devuelve el radicado. ' +
      'Si se indican categoría y prioridad, el ticket queda clasificado y asignado al técnico con menos carga; ' +
      'si no, queda abierto para que lo clasifique la mesa. Nunca pidas ni guardes contraseñas.',
    inputSchema: {
      solicitante: z.string().trim().min(2).max(120).describe('Nombre de la persona que reporta'),
      correo: z.string().trim().toLowerCase().email().describe('Correo del solicitante'),
      descripcion: z.string().trim().min(10).max(4000).describe('Qué está pasando, con al menos una frase'),
      area: z.string().trim().max(60).optional().describe('Área de la empresa, por ejemplo Contabilidad'),
      asunto: z.string().trim().max(200).optional(),
      categoria: z.enum(CATEGORIAS).optional(),
      prioridad: z.enum(PRIORIDADES).optional(),
    },
    annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: false },
  },
  seguro(async ({ solicitante, correo, descripcion, area, asunto, categoria, prioridad }) => {
    const cliente = await db.connect();
    try {
      await cliente.query('begin');
      const creado = await cliente.query(
        "select id, radicado from crear_ticket($1, $2, $3, $4, $5, 'claude')",
        [solicitante, correo, area || null, asunto || null, descripcion]
      );
      const { id, radicado } = creado.rows[0];
      let clasificacion = null;
      if (categoria && prioridad) {
        const c = await cliente.query(
          `select categoria, prioridad, estado, escalado, motivo_escalamiento, tecnico_nombre, fecha_limite_texto
           from clasificar_ticket($1::int, $2::text, $3::text, false, $4::text, null::smallint)`,
          [id, categoria, prioridad, 'Clasificado desde Claude Desktop']
        );
        clasificacion = c.rows[0];
      }
      await cliente.query('commit');
      return respuesta({
        mensaje: `Ticket ${radicado} creado.` + (clasificacion ? '' : ' Quedó sin clasificar: la mesa de ayuda lo clasificará.'),
        radicado,
        ...(clasificacion || {}),
      });
    } catch (e) {
      await cliente.query('rollback').catch(() => {});
      throw e;
    } finally {
      cliente.release();
    }
  })
);

// ---------------------------------------------------------------------
// 4. Arranque y cierre ordenado
// ---------------------------------------------------------------------
const transporte = new StdioServerTransport();
await server.connect(transporte);
console.error('[mesa-ti] Servidor MCP listo (6 herramientas).');

const cerrar = async () => {
  await db.end().catch(() => {});
  process.exit(0);
};
process.on('SIGINT', cerrar);
process.on('SIGTERM', cerrar);
process.stdin.on('close', cerrar);
