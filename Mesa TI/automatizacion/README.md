# /automatizacion — Flujos de n8n

Dos flujos exportados en JSON, listos para importar en n8n:

| Archivo | Qué hace |
|---|---|
| `01_recepcion_correo.json` | Lee los correos que llegan a la mesa de ayuda, valida, radica, llama al agente, asigna técnico y notifica |
| `02_alertas_vencimiento.json` | Cada 15 minutos busca tickets por vencer o vencidos y avisa al técnico (una sola vez por ticket) |

## Recorrido de una solicitud

```mermaid
flowchart LR
    A[Correo del usuario] --> B[Preparar y validar datos]
    B -->|correo propio o respuesta automática| X[Se ignora]
    B -->|dato inválido| C[Responder: qué falta]
    B -->|válido| D[(crear_ticket → TI-0001)]
    D -->|error de base| E[Responder: no se pudo registrar]
    D --> F[Agente IA]
    F --> G[(clasificar_ticket)]
    G -->|error| H[Avisar a la mesa + confirmar al usuario]
    G -->|resuelto con base de conocimiento| I[Responder con los pasos]
    G -->|asignado a técnico| J[Confirmar al usuario]
    G --> K[Notificar al técnico]
```

## Instalación (una sola vez, ~20 minutos)

### 1. Base de datos
Cargar `datos/01_esquema.sql`, `02_seguridad.sql` y `03_datos_prueba.sql` en Supabase (ver `datos/README.md`).

### 2. n8n
Usamos **n8n en la nube** (cuenta de prueba de Sebastián), donde ya están importados los dos flujos. Ojo: la prueba gratuita de n8n Cloud dura pocos días; si vence antes de la sustentación, se puede correr local con los mismos JSON (necesita Node.js 20 o superior):

```bash
npx n8n
```
o con Docker:
```bash
docker run -it --rm -p 5678:5678 -e GENERIC_TIMEZONE=America/Bogota -v n8n_data:/home/node/.n8n docker.n8n.io/n8nio/n8n
```
Abrir http://localhost:5678, crear el usuario e importar los flujos (paso 5).
Este sistema funciona igual en la nube y local, porque n8n no llama a ningún servidor en `localhost`: habla con Supabase y con Gmail, que son públicos.

### 3. Correo de la mesa de ayuda
Cuenta: `proyectofinalsda@gmail.com` (creada solo para este proyecto). Los flujos usan los **nodos de Gmail de n8n** con inicio de sesión de Google (OAuth), así que **no hace falta verificación en 2 pasos ni contraseña de aplicación**, y ninguna clave del correo queda guardada en n8n ni en el repositorio.

### 4. Credenciales en n8n (menú *Credentials*)
| Credencial | Cómo se crea |
|---|---|
| **Gmail OAuth2 API** (`Gmail Mesa TI`) | *Create credential* → *Gmail OAuth2 API* → **Sign in with Google** con la cuenta de la mesa → aceptar los permisos |
| **Postgres** (`Supabase Mesa TI`) | En Supabase: *Connect* → *Direct* → *Session pooler*. Host `aws-0-us-west-2.pooler.supabase.com` · Base `postgres` · Usuario `postgres.rttufxoxagaccllhrimb` · Contraseña de la base · Puerto `5432` · SSL `Require` |

> Usen el **Session pooler** y no la conexión directa: la directa solo funciona con IPv6 y casi ninguna red de casa o de la universidad lo tiene.

### 5. Importar los flujos
1. Los JSON ya traen el correo de la mesa (`proyectofinalsda@gmail.com`). Si cambian de cuenta, busquen y reemplacen esa dirección en los dos archivos.
2. En n8n: *Create workflow* → menú `⋯` → *Import from file* → elegir el JSON.
3. Abrir cada nodo de Gmail y de Postgres y seleccionar su credencial (si no quedó seleccionada sola).
4. Guardar y **activar** los dos flujos (interruptor *Active*).

### 6. Correos de los técnicos
Para recibir las notificaciones en la demo, poner los correos del equipo en la tabla `tecnicos` (líneas comentadas al final de `datos/03_datos_prueba.sql`).

## Contrato con el agente de IA

En el flujo 01 hay un nodo **«Agente IA (stub · reemplazar)»**: clasifica por palabras clave para poder probar todo desde ya. El responsable del agente lo reemplaza por el nodo *AI Agent*; lo único que debe respetar es la salida. Por cada ticket, el nodo que quede antes de «Clasificar y asignar técnico» debe entregar:

```json
{
  "id_ticket": 41,
  "categoria": "hardware",
  "prioridad": "alta",
  "escalar": false,
  "motivo": "No enciende y el usuario tiene reunión con un cliente: impacto alto",
  "id_solucion": 0
}
```

| Campo | Valores |
|---|---|
| `id_ticket` | El `id` que devuelve «Crear ticket» (llega en `$json.id`) |
| `categoria` | `hardware`, `software`, `red`, `accesos`, `otro` |
| `prioridad` | `alta`, `media`, `baja` |
| `escalar` | `true` si debe atenderlo una persona |
| `motivo` | Texto corto con la razón (sirve para la bitácora) |
| `id_solucion` | `id` de `base_conocimiento` si encontró solución; `0` si no |

El agente recibe del nodo anterior `id`, `radicado`, `solicitante`, `correo_solicitante`, `area`, `asunto` y `descripcion`. Para buscar soluciones puede usar la función `buscar_solucion(texto)` como herramienta.
Aunque el agente se equivoque, la base aplica las reglas del caso: las contraseñas siempre se escalan y la prioridad alta nunca se resuelve sola.

## Manejo de errores

| Situación | Qué pasa |
|---|---|
| Correo sin descripción o muy corto | Se responde explicando qué falta, sin crear ticket |
| Correo de la propia mesa, respuesta automática o *mailer-daemon* | Se ignora (evita ciclos) |
| Falla la base al crear el ticket | Se avisa al usuario que reintente |
| Falla el agente o la clasificación | El ticket queda creado; se avisa a la mesa para clasificarlo a mano y se confirma el radicado al usuario |
| Falla el envío de un correo | El flujo sigue (el ticket ya quedó guardado) y el error se ve en *Executions* |
| Tickets por vencer | Una sola alerta por ticket; si cambia la prioridad, se puede volver a alertar |

## Pruebas (casos normales y de error)

| # | Enviar al correo de la mesa | Resultado esperado |
|---|---|---|
| 1 | «No me prende el computador y tengo reunión con un cliente en una hora» | Ticket `TI-xxxx` · hardware · **alta** · técnico asignado · confirmación al usuario y aviso al técnico |
| 2 | «La impresora no imprime, sale la hoja en blanco» | Si el agente encuentra la solución: respuesta con los pasos y ticket **resuelto** |
| 3 | «Olvidé mi contraseña del correo» | Ticket **escalado** a un técnico; el correo dice que nunca se envían contraseñas |
| 4 | «hola» | Respuesta pidiendo describir el problema; **no** se crea ticket |
| 5 | Correo con la línea `Área: Contabilidad` | El ticket guarda el área |
| 6 | Correr `datos/04_datos_demo.sql` y esperar 15 minutos | Llegan alertas de los tickets por vencer |

## Para la sustentación
1. Correr `datos/04_datos_demo.sql` antes de empezar.
2. Mostrar: un correo real entrando (prueba 1), un dato inválido bien rechazado (prueba 4) y el ticket apareciendo en Supabase.
3. Pasarle la palabra a quien muestra Claude Desktop: «¿qué tickets de alta prioridad están por vencer?».
