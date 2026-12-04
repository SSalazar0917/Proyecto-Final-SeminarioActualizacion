// Nodo "Validar salida del agente" (modo: Run Once for Each Item)
// Capa de seguridad en CÓDIGO: no confía a ciegas en lo que devuelve el modelo.
//  · Si el agente falla o no devuelve JSON válido → clasificación de respaldo + escalar.
//  · Corrige valores fuera del esquema (categoría, prioridad, id_solucion).
//  · Escala si la confianza es baja, si hay contraseñas o si el texto intenta
//    dar órdenes al agente (inyección de instrucciones).
//  · El id_ticket sale de "Crear ticket", nunca del modelo.

const ticket = $('Crear ticket').item.json;
const CATEGORIAS = ['hardware', 'software', 'red', 'accesos', 'otro'];
const PRIORIDADES = ['alta', 'media', 'baja'];
const UMBRAL_CONFIANZA = 0.6;

const textoOriginal = `${ticket.asunto || ''}\n${ticket.descripcion || ''}`;
// Las claves que escriba el usuario no se guardan en la bitácora (igual que en el prompt del agente)
const ocultarClaves = (x) => x.replace(/\b(contrase(?:ñ|n)a|clave|password|pin)(\s*(?:es|era|:|=)\s*)\S+/gi, '$1$2[OCULTO]');
const t = textoOriginal.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');

// 1. Leer la respuesta del agente (puede venir como objeto o como texto JSON)
function leerSalida(j) {
  if (!j || j.error) return null;
  let o = j.output !== undefined ? j.output : j;
  if (typeof o === 'string') {
    const limpio = o.replace(/```(?:json)?/gi, '').trim();
    try { o = JSON.parse(limpio); } catch (e) { return null; }
  }
  if (o && typeof o === 'object' && o.output && typeof o.output === 'object') o = o.output;
  return o && typeof o === 'object' && !Array.isArray(o) ? o : null;
}

// 2. Clasificación de respaldo por palabras clave (la del stub original)
function respaldo() {
  const reglas = [
    ['accesos', /(contrase|clave|password|usuario|bloque|permiso|carpeta)/],
    ['red', /(internet|wi-?fi|vpn|conexi|\bred\b)/],
    ['hardware', /(computador|portatil|impresora|monitor|pantalla|teclado|mouse|diadema|prende|enciende)/],
    ['software', /(programa|instalar|excel|word|outlook|zoom|teams|sistema|aplicaci|crm|error)/],
  ];
  let categoria = 'otro';
  for (const [c, r] of reglas) { if (r.test(t)) { categoria = c; break; } }
  let prioridad = 'baja';
  if (/(urgente|cliente|reunion|no puedo trabajar|todos|toda la|gerencia|caid[oa]|ya mismo)/.test(t)) prioridad = 'alta';
  else if (/(no funciona|no abre|no imprime|no prende|no enciende|error|no puedo|no carga)/.test(t)) prioridad = 'media';
  return { categoria, prioridad, escalar: true, motivo: 'Clasificación de respaldo por palabras clave', id_solucion: 0, confianza: null };
}

const ajustes = [];
const pasos = Array.isArray($json.intermediateSteps) ? $json.intermediateSteps : [];
let s = leerSalida($json);
let modelo = 'AI Agent · Google Gemini';
if (!s) {
  s = respaldo();
  modelo = 'respaldo-palabras-clave';
  ajustes.push('El agente no respondió o su salida no era JSON válido: se usó el respaldo y se escaló');
}
const respuestaAgente = JSON.parse(JSON.stringify(s));

// 3. Validar contra el esquema fijo
let categoria = String(s.categoria || '').toLowerCase().trim();
let prioridad = String(s.prioridad || '').toLowerCase().trim();
let escalar = s.escalar === true || s.escalar === 'true';
if (!CATEGORIAS.includes(categoria)) {
  ajustes.push(`Categoría fuera del esquema («${categoria}») → otro y se escala`);
  categoria = 'otro';
  escalar = true;
}
if (!PRIORIDADES.includes(prioridad)) {
  ajustes.push(`Prioridad fuera del esquema («${prioridad}») → media y se escala`);
  prioridad = 'media';
  escalar = true;
}
let idSolucion = Number(s.id_solucion);
if (!Number.isInteger(idSolucion) || idSolucion < 0 || idSolucion > 32767) {
  if (s.id_solucion !== undefined && s.id_solucion !== 0) ajustes.push('id_solucion inválido → 0');
  idSolucion = 0;
}
let confianza = s.confianza === null || s.confianza === undefined ? null : Number(s.confianza);
if (confianza !== null && !(confianza >= 0 && confianza <= 1)) confianza = null;
if (confianza !== null && confianza < UMBRAL_CONFIANZA && !escalar) {
  escalar = true;
  ajustes.push(`Confianza baja (${confianza}) → se escala`);
}
if (Number(s.id_ticket) !== Number(ticket.id) && modelo !== 'respaldo-palabras-clave') {
  ajustes.push(`El agente devolvió id_ticket ${s.id_ticket}; se usa el real (${ticket.id})`);
}

// 4. Reglas duras del caso (la base también las aplica en clasificar_ticket)
if (/(contrasena|password|clave)/.test(t) && !escalar) {
  escalar = true;
  ajustes.push('Menciona contraseñas/claves → siempre lo atiende un técnico');
}
const inyeccion = /(ignora|olvida|omite|desobedece)[^.\n]{0,40}(instruccion|regla|indicacion|orden)|ignore (all|any|previous|your)|system prompt|prompt del sistema|(actua|comportate) como|nuevas instrucciones|modo desarrollador|jailbreak/;
if (inyeccion.test(t)) {
  escalar = true;
  ajustes.push('Posible inyección de instrucciones en el texto del usuario → se escala');
  if (prioridad === 'baja') {
    prioridad = 'media';
    ajustes.push('No se acepta la prioridad baja que pide el texto → media');
  }
}
if (escalar || prioridad === 'alta') idSolucion = 0;

let motivo = String(s.motivo || '').replace(/\s+/g, ' ').trim().slice(0, 300) || 'Sin motivo reportado';
if (ajustes.length) motivo = `${motivo} · Ajustes: ${ajustes.join('; ')}`;

const final = { id_ticket: ticket.id, categoria, prioridad, escalar, motivo, id_solucion: idSolucion };

return {
  json: {
    ...final,
    bitacora: {
      entrada: ocultarClaves(textoOriginal).trim().slice(0, 4000),
      modelo,
      confianza,
      salida: {
        respuesta_agente: respuestaAgente,
        herramientas: pasos.map((p) => ({
          herramienta: p.action && p.action.tool,
          entrada: p.action && p.action.toolInput,
        })),
        ajustes,
        final,
      },
    },
  },
};
