# Matriz de exposición de datos

Qué dato ve cada parte del sistema y por qué. Principio usado: **cada componente recibe solo lo que necesita para su tarea** (minimización de datos).

- **MCP:** lo que el servidor MCP puede devolver a Claude Desktop.
- **Agente:** lo que se envía al modelo de IA (Google Gemini, servicio externo).
- **Correos:** lo que sale en los correos automáticos de n8n.
- **Bitácora:** lo que queda en la tabla `bitacora_agente`.

| Dato | MCP | Agente (Gemini) | Correos | Bitácora | Por qué |
|---|---|---|---|---|---|
| Radicado (`TI-0001`) | Sí | Sí | Sí | Sí (id) | Identifica el caso; no es dato personal |
| Descripción del problema | Sí | Sí, **con claves ocultas** | Sí (al técnico y a la mesa) | Sí, **con claves ocultas** | Es lo que hay que clasificar y atender |
| Asunto del correo | Sí | Sí, con claves ocultas | No | Sí, con claves ocultas | Ayuda a clasificar |
| Área del solicitante | Sí | Sí | No | No | Sirve para detectar incidentes de un área completa |
| Nombre del solicitante | Sí | **No** | Sí (saludo y aviso al técnico) | No | El técnico debe saber a quién atiende; el modelo no lo necesita para clasificar |
| Correo del solicitante | Sí | **No** | Sí (destinatario y aviso al técnico) | No | Necesario para responder; el modelo no lo necesita |
| Historial de tickets del mismo solicitante | Sí | Sí, resumido (radicado, categoría, estado, 150 caracteres) | No | Solo qué herramienta se usó | Detectar problemas repetidos |
| Tickets abiertos de otras personas (últimas horas) | Sí | Sí, resumido (área, categoría, 120 caracteres, sin nombres ni correos) | No | Solo qué herramienta se usó | Detectar incidentes masivos |
| Nombre y correo del técnico | Sí | No | Sí (confirmación al usuario: solo nombre) | No | El usuario sabe quién lo atiende; el técnico recibe el aviso |
| Motivo de escalamiento | Sí | Lo genera el agente | Sí (solo al técnico) | Sí | Explica por qué lo atiende una persona |
| Pasos de la base de conocimiento | Sí | Sí | Sí (respuesta automática) | No | Son públicos dentro de la empresa |
| Contraseñas que escriba el usuario | **Nunca** se devuelven a propósito¹ | **Nunca** (se reemplazan por `[OCULTO]` antes de enviar) | **Nunca** se envían claves; el correo avisa que no se piden por correo | **Nunca** (ocultas) | Regla del caso: lo de contraseñas siempre lo atiende un técnico |
| Claves de API (Gemini) y contraseña de la base | No | No | No | No | Solo en las credenciales cifradas de n8n y en `mcp/.env` (fuera del repositorio) |
| Tablas por la API pública de Supabase | — | — | — | — | Cerradas: RLS activo sin políticas y permisos revocados a `anon`/`authenticated` (`datos/02_seguridad.sql`) |

¹ La descripción guardada en `tickets` es el texto original del usuario. Si alguien escribe su clave en el correo, queda en esa columna, que solo ven la base y los técnicos. Por eso el correo de confirmación dice que nunca se piden claves, y un técnico le pide al usuario cambiarla.

## Dónde vive cada secreto

| Secreto | Dónde está | Dónde **no** debe estar |
|---|---|---|
| API key de Gemini | Credencial *Google Gemini (PaLM) API* de n8n (cifrada) | Repositorio, flujos exportados, capturas |
| Contraseña de Supabase | Credencial *Postgres* de n8n y `mcp/.env` | Repositorio, `PENDIENTES.md`, archivos de texto sueltos |
| Cuenta de Gmail de la mesa | Inicio de sesión OAuth de Google en n8n (no hay contraseña guardada) | Repositorio |

Los flujos exportados de n8n (`*.json`) **no** incluyen las claves: solo el nombre de la credencial. Antes de cada entrega:

```bash
git grep -n -i -E "api[_-]?key|password|secret|token|postgresql://[^ ]*:[^ ]*@|AIza" -- . ':!*.md'
```

Si una clave llegó a un commit, borrarla no basta: queda en el historial. Hay que **cambiarla** (rotarla) en el servicio y limpiar el historial.

## Riesgos que quedan (y cómo se mitigan)

| Riesgo | Mitigación |
|---|---|
| Inyección de instrucciones en el correo | Texto delimitado como dato en el prompt + detección en código que escala + la base no deja cerrar prioridad alta (ver `prueba_inyeccion.md`) |
| El modelo inventa valores (categoría, id de solución) | Esquema JSON fijo + validación en código + llave foránea en la base |
| Gemini no responde (cuota gratuita, red) | Clasificación de respaldo por palabras clave y escalamiento; el ticket nunca se pierde |
| Las herramientas permiten al modelo leer tickets de otros | Solo consultas fijas con parámetros (no puede escribir SQL), columnas recortadas, sin nombres ni correos, máximo 5/15 filas |
| El agente cierra tickets | Ninguna herramienta del agente modifica tickets; la clasificación la guarda un nodo fijo, y `actualizar_estado` bloquea cerrar alta para `agente`/`claude` |
