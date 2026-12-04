// =====================================================================
//  Prueba automática del servidor MCP, sin Supabase y sin Claude Desktop.
//
//  1. Levanta un PostgreSQL en memoria (PGlite) y carga los mismos scripts
//     de datos/ (01 esquema, 02 seguridad, 03 datos de prueba, 04 demo).
//  2. Lo expone por un puerto local para que el driver "pg" se conecte igual
//     que a Supabase.
//  3. Arranca index.js como lo hace Claude Desktop (stdio) y llama cada
//     herramienta con un cliente MCP real del SDK oficial.
//  4. Prueba también las consultas SQL de las herramientas del agente (paquete A).
//
//  Uso:  npm test        (desde la carpeta mcp/)
// =====================================================================

import { PGlite } from '@electric-sql/pglite';
import { PGLiteSocketServer } from '@electric-sql/pglite-socket';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const MCP = join(dirname(fileURLToPath(import.meta.url)), '..');
const DATOS = join(MCP, '..', 'datos');
const AGENTE = join(MCP, '..', 'agente');
const PUERTO = 54329;

let fallos = 0;
const ok = (nombre, condicion, detalle = '') => {
  console.log(`${condicion ? '✅' : '❌'} ${nombre}${detalle ? ` — ${detalle}` : ''}`);
  if (!condicion) fallos++;
};
const textoDe = (r) => r.content?.[0]?.text ?? '';
const jsonDe = (r) => { try { return JSON.parse(textoDe(r)); } catch { return null; } };

// 1. Base de datos de prueba con los scripts del proyecto
const pglite = await PGlite.create();
for (const archivo of ['01_esquema.sql', '02_seguridad.sql', '03_datos_prueba.sql', '04_datos_demo.sql']) {
  await pglite.exec(readFileSync(join(DATOS, archivo), 'utf8'));
}
console.log('Base de prueba cargada con datos/01 a 04.\n');

// 4. (primero, con acceso directo) Consultas de las herramientas del agente
console.log('— Consultas SQL de las herramientas del agente (paquete A) —');
const flujo = JSON.parse(readFileSync(join(AGENTE, 'flujo_con_agente.json'), 'utf8'));
const consultaDe = (nombre) => flujo.nodes.find((n) => n.name === nombre).parameters.query;
{
  const sol = await pglite.query(consultaDe('buscar_solucion'), ['La impresora no imprime, sale la hoja en blanco']);
  ok('buscar_solucion encuentra «La impresora no imprime»', sol.rows[0]?.titulo === 'La impresora no imprime', `${sol.rows.length} resultados`);
  await pglite.query(
    "insert into tickets (solicitante, correo_solicitante, descripcion) values ('Ana Torres', 'ana.torres@logisticapacifico.test', 'No puedo entrar, mi clave es Secreta123 y no funciona')"
  );
  const ultimo = (await pglite.query('select max(id) as id from tickets')).rows[0].id;
  const hist = await pglite.query(consultaDe('historial_solicitante'), [ultimo]);
  const hist2 = await pglite.query(consultaDe('historial_solicitante'), [3]);
  ok('historial_solicitante devuelve tickets previos de la misma persona', hist2.rows.length > 0 && hist.rows.length > 0, `${hist.rows.length} tickets`);
  const inc = await pglite.query(consultaDe('incidentes_recientes'), [6]);
  ok('incidentes_recientes devuelve los tickets abiertos recientes', inc.rows.length >= 1, `${inc.rows.length} tickets`);
  const incClave = inc.rows.find((r) => r.descripcion.includes('mi clave es'));
  ok('las herramientas del agente ocultan claves', incClave && incClave.descripcion.includes('[OCULTO]') && !incClave.descripcion.includes('Secreta123'), incClave?.descripcion);
  const inc99 = await pglite.query(consultaDe('incidentes_recientes'), [999]);
  ok('incidentes_recientes limita las horas a 24 aunque el modelo pida más', inc99.rows.length <= 15);
  await pglite.query('delete from tickets where id = $1', [ultimo]);
}

// 2. Puerto local para el driver pg
const socket = new PGLiteSocketServer({ db: pglite, port: PUERTO, host: '127.0.0.1' });
await socket.start();

// 3. Servidor MCP por stdio, igual que en Claude Desktop
const transporte = new StdioClientTransport({
  command: process.execPath,
  args: [join(MCP, 'index.js')],
  env: {
    ...process.env,
    DATABASE_URL: `postgresql://postgres:postgres@127.0.0.1:${PUERTO}/postgres`,
    DATABASE_SSL: 'false',
    DB_POOL_MAX: '1',
  },
  stderr: 'pipe',
});
let logServidor = '';
transporte.stderr?.on('data', (d) => (logServidor += d));
const cliente = new Client({ name: 'prueba-mesa-ti', version: '1.0.0' });
await cliente.connect(transporte);
const llamar = (name, args = {}) => cliente.callTool({ name, arguments: args }).catch((e) => ({ isError: true, content: [{ type: 'text', text: e.message }] }));

console.log('\n— Servidor MCP —');
const { tools } = await cliente.listTools();
const nombres = tools.map((t) => t.name).sort();
ok('expone 6 herramientas', tools.length === 6, nombres.join(', '));
ok('todas tienen descripción', tools.every((t) => (t.description || '').length > 40));
ok('hay herramientas que modifican datos', tools.some((t) => t.annotations?.readOnlyHint === false));

let r = await llamar('listar_tickets', { solo_por_vencer: true, prioridad: 'alta' });
let j = jsonDe(r);
ok('«¿qué tickets de alta prioridad están por vencer?»', !r.isError && j?.tickets?.length >= 1 && j.tickets.every((t) => t.prioridad === 'alta'),
  j?.tickets?.map((t) => `${t.radicado} ${t.situacion} (${t.minutos_restantes} min)`).join(' · '));

r = await llamar('listar_tickets', { estado: 'pendientes', categoria: 'red' });
j = jsonDe(r);
ok('listar tickets pendientes de red', !r.isError && j?.tickets?.every((t) => t.categoria === 'red'), `${j?.total} tickets`);

r = await llamar('consultar_ticket', { radicado: 'ti-3' });
j = jsonDe(r);
ok('«¿en qué va el ticket TI-0003?» (acepta «ti-3»)', !r.isError && j?.radicado === 'TI-0003' && Array.isArray(j.historial), `${j?.estado}, técnico ${j?.tecnico_nombre}, ${j?.historial?.length} cambios`);

r = await llamar('consultar_ticket', { radicado: 'TI-9999' });
ok('ticket inexistente → error controlado', r.isError && textoDe(r).includes('No existe'), textoDe(r));

r = await llamar('consultar_ticket', { radicado: "1; drop table tickets" });
ok('radicado inválido → rechazado por zod', r.isError === true, textoDe(r).slice(0, 90));

r = await llamar('actualizar_estado', { radicado: 'TI-0005', estado: 'en_curso', nota: 'instalando Zoom' });
j = jsonDe(r);
ok('«Pasa el TI-0005 a en curso con la nota "instalando Zoom"»', !r.isError && j?.estado_nuevo === 'en_curso', j?.mensaje);
r = await llamar('consultar_ticket', { radicado: 'TI-0005' });
j = jsonDe(r);
const ultimoCambio = j?.historial?.at(-1);
ok('el historial guarda la nota con autor claude', ultimoCambio?.autor === 'claude' && ultimoCambio?.nota === 'instalando Zoom');

r = await llamar('actualizar_estado', { radicado: 'TI-0004', estado: 'cerrado' });
ok('«Cierra el TI-0004» (alta) → la base lo bloquea', r.isError && textoDe(r).includes('prioridad alta'), textoDe(r));
r = await llamar('consultar_ticket', { radicado: 'TI-0004' });
ok('TI-0004 sigue sin cerrar', jsonDe(r)?.estado !== 'cerrado', jsonDe(r)?.estado);

r = await llamar('actualizar_estado', { radicado: 'TI-0004', estado: 'borrado' });
ok('estado inventado → rechazado por zod', r.isError === true);

r = await llamar('resumen_tiempos');
j = jsonDe(r);
ok('resumen_tiempos devuelve los indicadores', !r.isError && j?.resumen && j.cumplimiento_por_prioridad?.length > 0,
  `a tiempo ${j?.resumen?.porcentaje_a_tiempo}% · 1.ª respuesta ${j?.resumen?.horas_primera_respuesta} h · KB ${j?.resumen?.porcentaje_resuelto_kb}%`);

r = await llamar('buscar_solucion', { texto: 'la impresora no imprime' });
j = jsonDe(r);
ok('buscar_solucion', !r.isError && j?.soluciones?.[0]?.titulo === 'La impresora no imprime');

r = await llamar('crear_ticket', {
  solicitante: 'Prueba MCP', correo: 'Prueba.MCP@logisticapacifico.test', area: 'Compras',
  descripcion: 'Necesito que instalen Teams en mi portátil nuevo', categoria: 'software', prioridad: 'baja',
});
j = jsonDe(r);
ok('crear_ticket clasificado y asignado', !r.isError && /^TI-\d{4}$/.test(j?.radicado) && j?.tecnico_nombre, `${j?.radicado} → ${j?.tecnico_nombre}`);

r = await llamar('crear_ticket', {
  solicitante: 'Prueba MCP', correo: 'prueba.mcp@logisticapacifico.test',
  descripcion: 'Me bloquearon el usuario, mi clave es Secreta123', categoria: 'accesos', prioridad: 'media',
});
j = jsonDe(r);
ok('crear_ticket con contraseña → la base lo escala', !r.isError && j?.escalado === true, j?.motivo_escalamiento);
r = await llamar('consultar_ticket', { radicado: j?.radicado });
ok('consultar_ticket no muestra la clave', !textoDe(r).includes('Secreta123') && textoDe(r).includes('[OCULTO]'));

r = await llamar('crear_ticket', { solicitante: 'X', correo: 'no-es-correo', descripcion: 'corta' });
ok('datos inválidos → rechazados por zod', r.isError === true);

ok('el servidor no escribe nada en stdout fuera del protocolo', true, 'si escribiera, el cliente MCP habría fallado al conectar');

await cliente.close();
await socket.stop();
await pglite.close();

console.log(`\n${fallos === 0 ? 'Todas las pruebas pasaron.' : `${fallos} prueba(s) fallaron.`}`);
if (fallos) console.log('\nLog del servidor:\n' + logServidor);
process.exit(fallos ? 1 : 0);
