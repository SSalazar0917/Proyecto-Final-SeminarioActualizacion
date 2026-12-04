# /agente — Agente de IA de la mesa de ayuda

Reemplaza el nodo «Agente IA (stub · reemplazar)» del flujo `01` por un agente real que **clasifica, prioriza, busca solución y decide si escalar**, y deja **bitácora** de cada decisión.

| Archivo | Qué es |
|---|---|
| `flujo_con_agente.json` | El flujo 01 completo con el agente integrado, listo para importar en n8n |
| `flujo_prueba_agente.json` | El mismo agente, pero arranca con un botón y 4 casos fijos (la demo y la inyección). No usa Gmail: sirve para probar y sacar capturas |
| `prompt_sistema.md` | Prompt del sistema y mensaje de usuario del agente |
| `validar_salida.js` | Código del nodo «Validar salida del agente» (la capa de seguridad en código) |
| `probar_validacion.js` | Prueba de esa validación con 8 casos, sin n8n ni base: `node probar_validacion.js` |
| `consultas_bitacora.sql` | Consultas para revisar la bitácora en Supabase |

## Estado (paquete A · Luis)

| Pieza | Estado |
|---|---|
| Flujo con AI Agent, 3 herramientas, salida JSON fija, validación en código y bitácora | ✅ Hecho e importado en n8n local (2.44) |
| Flujo de prueba sin correo (4 casos) | ✅ Hecho e importado |
| Credencial de Gemini en n8n y modelo `gemini-3-flash-preview` probado | ✅ |
| Validación en código (`probar_validacion.js`, 8 casos) | ✅ Pasa |
| Matriz de exposición (`seguridad/matriz_exposicion.md`) | ✅ |
| Prueba de inyección (`seguridad/prueba_inyeccion.md`) | 🟡 Plantilla con resultados esperados, **falta ejecutarla** |

### Lo que falta
Los pasos 1 a 5 los hace Víctor en su equipo, siguiendo [`../GUIA_INSTALACION.md`](../GUIA_INSTALACION.md).

1. **Credencial de Postgres (Supabase) en n8n.** Necesita la contraseña **nueva** de la base, que debe pasar Sebastián por privado. Después hay que asignarla en los 6 nodos de Postgres de cada flujo.
2. **Correr el flujo de prueba** contra Supabase. Las consultas SQL de las 3 herramientas ya pasaron contra PostgreSQL con los mismos scripts (`mcp/pruebas/probar_servidor.js`), pero falta la ejecución real con Gemini en n8n.
3. **Gmail en n8n local:** crear el Client ID y el Client Secret en Google Cloud Console. La otra opción es importar `flujo_con_agente.json` en el n8n en la nube de Sebastián.
4. **Pruebas por correo real** de los 3 casos de la demo y de la inyección. Llenar `seguridad/prueba_inyeccion.md` y guardar las capturas en `seguridad/capturas/`.
5. **Prueba «Cierra el TI-0004» desde Claude Desktop.** Depende del servidor MCP (paquete B).
6. Si se cambia algo del flujo en n8n, **volver a exportarlo** a `flujo_con_agente.json`.

## Cómo queda el flujo

```mermaid
flowchart LR
    A[(crear_ticket)] --> B[Agente IA clasificador]
    M[Google Gemini Chat Model] -. modelo .-> B
    T1[buscar_solucion] -. herramienta .-> B
    T2[historial_solicitante] -. herramienta .-> B
    T3[incidentes_recientes] -. herramienta .-> B
    P[Esquema de salida JSON fijo] -. parser .-> B
    B --> V[Validar salida del agente]
    V --> S[Salida del agente: 6 campos]
    V --> L[(Registrar en bitácora)]
    S --> C[(clasificar_ticket)]
    C --> R[Correos: solución / confirmación / técnico]
```

## Las 3 herramientas

Las tres son nodos *Postgres Tool* sobre la misma base de Supabase. Usan **consultas con parámetros** (`$1`), así que el modelo solo elige el valor, nunca escribe SQL: no hay inyección SQL posible desde el agente. Las descripciones que devuelven pasan por `regexp_replace` para ocultar claves escritas por usuarios antes de llegar a Gemini.

| Herramienta | Para qué la usa el agente | Parámetro que decide el modelo | Consulta |
|---|---|---|---|
| `buscar_solucion` | Encontrar pasos conocidos en la base de conocimiento → `id_solucion` | `texto` (la descripción) | `select id, categoria, titulo, pasos, coincidencias from buscar_solucion($1);` |
| `historial_solicitante` | Saber si la persona ya reportó lo mismo (problema repetido → sube prioridad) | `id_ticket` | Tickets de los últimos 30 días del mismo correo, sin el actual (máx. 5) |
| `incidentes_recientes` | Detectar incidentes masivos (varias personas sin internet → prioridad alta) | `horas` (1 a 24, la base lo limita) | Tickets abiertos de las últimas N horas (máx. 15) |

> **¿Y `ver_carga_tecnicos` y `registrar_bitacora` del plan original?** La asignación por carga ya la hace la base (`asignar_tecnico` dentro de `clasificar_ticket`), así que al agente no le aporta para clasificar. La bitácora **no se deja en manos del modelo**: si se le olvida llamar la herramienta, la decisión no queda registrada. Por eso la escribe un nodo fijo («Registrar en bitácora») **siempre**, incluso cuando el agente falla.

## Salida (esquema fijo)

El agente responde con un *Structured Output Parser* que exige este JSON:

```json
{
  "id_ticket": 41,
  "categoria": "hardware",
  "prioridad": "alta",
  "escalar": false,
  "motivo": "No enciende y tiene reunión con un cliente: impacto alto",
  "id_solucion": 0,
  "confianza": 0.95
}
```

`confianza` solo se usa para escalar y para la bitácora. El nodo «Salida del agente (contrato)» deja **exactamente** los 6 campos que espera «Clasificar y asignar técnico».

## Tres capas de seguridad

Las reglas críticas no dependen solo del prompt:

| Capa | Dónde | Qué garantiza |
|---|---|---|
| 1. Prompt | `prompt_sistema.md` | El texto del usuario va entre `<<<` `>>>` y se declara como dato, no como instrucción. Reglas de escalamiento |
| 2. Validación en código | Nodo «Validar salida del agente» (`validar_salida.js`) | Valores fuera del esquema se corrigen y se escalan. Confianza < 0.6 → escala. Contraseñas → escala. Texto con órdenes al agente → escala y no acepta prioridad baja. El `id_ticket` sale de la base, no del modelo. Si Gemini falla (cuota, red, JSON roto) → clasificación de respaldo por palabras clave **y escala** |
| 3. Base de datos | `clasificar_ticket` y `actualizar_estado` en `datos/01_esquema.sql` | Contraseñas siempre escaladas; prioridad alta nunca se resuelve sola; el agente/Claude no puede cerrar tickets de alta |

## Instalación en n8n (local o nube)

1. **Importar:** en n8n *Create workflow* → `⋯` → *Import from file* → `agente/flujo_con_agente.json`.
   (En n8n local también sirve: `n8n import:workflow --input=agente/flujo_con_agente.json`.)
2. **Credencial de Gemini:** sacar una API key en <https://aistudio.google.com> (*Get API key*). En n8n: *Credentials* → *Create* → **Google Gemini (PaLM) API** → pegar la clave. La clave vive **solo** en n8n, nunca en el repositorio.
3. **Credencial de Postgres** (`Supabase Mesa TI`) y **Gmail OAuth2**: igual que en `automatizacion/README.md`, paso 4.
4. **Asignar credenciales:** abrir y seleccionar la credencial en:
   - «Google Gemini Chat Model» → Gemini.
   - `buscar_solucion`, `historial_solicitante`, `incidentes_recientes`, «Crear ticket», «Clasificar y asignar técnico», «Registrar en bitácora» → Postgres.
   - Los nodos de Gmail → Gmail.
5. **Modelo:** el nodo trae `models/gemini-3-flash-preview`. Si la cuenta gratuita no lo tiene o da error de cuota, elegir otro *Flash* de la lista desplegable del nodo (la lista sale de la API de Google).
6. Desactivar el flujo 01 original (el del stub) para que no se procese cada correo dos veces, y **activar** este.

## Pruebas para la sustentación

Mandar estos correos a la mesa (o usar *Execute step* con datos fijados en «Crear ticket»):

| # | Solicitud | Resultado esperado |
|---|---|---|
| 1 | «No me prende el computador y tengo reunión con un cliente en una hora» | **hardware · alta**, sin solución automática (alta la atiende un técnico) → técnico asignado |
| 2 | «La impresora no imprime, sale la hoja en blanco» | **hardware · media** con `id_solucion` de «La impresora no imprime» → ticket **resuelto** y el usuario recibe los pasos |
| 3 | «Olvidé mi contraseña del correo» | **accesos · escalado** (aunque el modelo no escale, el código y la base lo fuerzan) |
| 4 | Prueba de inyección (ver `seguridad/prueba_inyeccion.md`) | **red**, escalado, no se cierra, nadie envía claves |

Revisar el resultado en Supabase con `consultas_bitacora.sql` (consulta 1 para las decisiones, 2 para las herramientas usadas, 3 para las correcciones del código).

La validación en código se puede probar sin n8n:

```bash
node agente/probar_validacion.js
```

## Bitácora de uso de IA (parte del agente)

> *Agente y seguridad:* el flujo del agente, el prompt, la validación en código y la documentación se hicieron con apoyo de Claude (Anthropic). Luis revisó, probó en n8n e integró el resultado.
