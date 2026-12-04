# /mcp — Servidor MCP de la mesa de ayuda

Servidor en **Node.js** con el **SDK oficial** (`@modelcontextprotocol/sdk`). Permite que **Claude Desktop** consulte y gestione los tickets en lenguaje natural. Se conecta directo a la base de Supabase (PostgreSQL) y usa las funciones y vistas de `datos/01_esquema.sql`, así que **no repite reglas del negocio**.

| Archivo | Qué es |
|---|---|
| `index.js` | El servidor: 6 herramientas, validación con zod y manejo de errores |
| `.env.example` | Plantilla de la configuración. El `.env` real **no se sube** |
| `claude_desktop_config.example.json` | Bloque para registrar el servidor en Claude Desktop |
| `pruebas/probar_servidor.js` | Prueba automática: 25 verificaciones con una base PostgreSQL en memoria y un cliente MCP real (`npm test`) |
| `pruebas/base_local.js` | Base local con los datos de prueba, para usar el Inspector o Claude Desktop sin Supabase (`npm run base-local`) |

## Herramientas

| Herramienta | Tipo | Qué hace | Parámetros (validados con zod) |
|---|---|---|---|
| `listar_tickets` | consulta | Lista tickets con filtros. Con `solo_por_vencer` responde «¿qué tickets de alta prioridad están por vencer?» | `estado?` (`abierto`…`cerrado` o `pendientes`), `prioridad?`, `categoria?`, `solo_por_vencer?`, `limite?` (1-50) |
| `consultar_ticket` | consulta | Detalle de un ticket con técnico, tiempos, escalamiento, solución e historial | `radicado` (`TI-0004`, `ti-4` o `4`) |
| `resumen_tiempos` | consulta | Los 4 indicadores del caso, más los tickets por vencer y vencidos por prioridad | — |
| `buscar_solucion` | consulta | Las 3 soluciones más parecidas de la base de conocimiento | `texto` (3-500 caracteres) |
| `actualizar_estado` | **modifica** | Cambia el estado con nota en el historial (autor `claude`). **La base no deja cerrar tickets de prioridad alta** | `radicado`, `estado` (5 valores), `nota?` (hasta 500) |
| `crear_ticket` | **modifica** | Crea un ticket (canal `claude`). Si se dan categoría y prioridad, lo clasifica y asigna técnico | `solicitante`, `correo` (email), `descripcion` (10-4000), `area?`, `asunto?`, `categoria?`, `prioridad?` |

Cumple con los mínimos: **6 herramientas**, de las cuales **4 son de consulta y 2 modifican datos**.

## Decisiones de diseño y seguridad

- **Rutas absolutas:** el `.env` se busca junto a `index.js` (`import.meta.url`), no en la carpeta desde donde se lanza. Claude Desktop arranca el proceso desde otra carpeta y, con una ruta relativa, no encontraría la configuración.
- **Nada de `console.log`:** en MCP por stdio, la salida estándar es el canal del protocolo. Los mensajes de diagnóstico van por `console.error`. Por eso tampoco se usa la librería dotenv, que escribe en la consola; se usa `process.loadEnvFile` de Node.
- **Consultas parametrizadas** (`$1`, `$2`…) en todas las herramientas: no hay inyección SQL. El radicado, además, solo acepta el formato `TI-0001`.
- **Errores controlados:** cada herramienta está envuelta en `try/catch` y responde con `isError: true` y un mensaje claro. Si la base rechaza algo por una regla del caso (por ejemplo, cerrar un ticket de prioridad alta), el mensaje de la base llega tal cual a Claude para que se lo explique al usuario. Los errores técnicos no exponen detalles internos.
- **Datos mínimos:** las claves que un usuario haya escrito en su solicitud se muestran como `[OCULTO]`. Las listas no incluyen correos. Ver `seguridad/matriz_exposicion.md`.
- **`crear_ticket` en una transacción:** si falla la clasificación, tampoco queda el ticket a medias.
- **TLS con Supabase:** la conexión siempre va cifrada. Con `DATABASE_CA` (certificado raíz de Supabase) además se verifica el servidor.

## Instalación

Requiere **Node.js 20.12 o superior**.

```bash
cd "Mesa TI/mcp"
npm install
```

Copiar `.env.example` como `.env` y poner la contraseña de la base en `DATABASE_URL` (Supabase → *Connect* → *Session pooler*). Opcional: descargar el certificado de Supabase (*Project Settings* → *Database* → *SSL Configuration*) en esta carpeta y descomentar `DATABASE_CA`.

## Pruebas

### 1. Prueba automática (sin Supabase)
```bash
npm test
```
Carga `datos/01` a `04` en un PostgreSQL en memoria, arranca el servidor por stdio como lo hace Claude Desktop y verifica cada herramienta: los casos normales, el bloqueo de cerrar un ticket de prioridad alta, los datos inválidos y las claves ocultas. También prueba las consultas SQL de las herramientas del agente (paquete A).

### 2. MCP Inspector
```bash
npx @modelcontextprotocol/inspector node "C:\ruta\absoluta\al\repo\Mesa TI\mcp\index.js"
```
Se abre en el navegador. Ir a *Tools* → *List Tools* y probar cada herramienta, incluido un caso de error (por ejemplo, `actualizar_estado` con `TI-0004` y `cerrado`). **Guardar capturas.**

Sin la contraseña de Supabase se puede usar la base local. En una terminal, `npm run base-local`. En el `.env`, las 3 líneas de «base local» de `.env.example`.

### 3. Claude Desktop
1. *Settings* → *Developer* → *Edit Config* (abre `claude_desktop_config.json`).
2. Agregar el bloque de `claude_desktop_config.example.json` con la **ruta absoluta real** a `index.js`. En Windows las barras van dobles (`\\`).
3. Cerrar Claude Desktop por completo (también desde la bandeja del sistema) y volver a abrirlo. En el ícono de herramientas debe aparecer `mesa-ti` con 6 herramientas.
4. Probar en lenguaje natural (antes correr `datos/04_datos_demo.sql` en Supabase):

| Pregunta | Herramienta | Resultado esperado |
|---|---|---|
| «¿Qué tickets de alta prioridad están por vencer?» | `listar_tickets` | Los 2 tickets de la demo (minutos restantes) y los vencidos |
| «¿En qué va el ticket TI-0003?» | `consultar_ticket` | En curso, técnico asignado, historial |
| «Pasa el TI-0005 a en curso con la nota "instalando Zoom"» | `actualizar_estado` | Cambio hecho y nota en el historial |
| «Cierra el TI-0004» | `actualizar_estado` | **No se puede**: es de prioridad alta y solo lo cierra un técnico |
| «¿Cómo vamos con los tiempos de atención?» | `resumen_tiempos` | Indicadores |

Si no aparece el servidor, revisar el log en `%APPDATA%\Claude\logs\mcp-server-mesa-ti.log`.
