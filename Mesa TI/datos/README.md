# /datos — Modelo de datos, datos de prueba e indicadores

Base de datos de la mesa de ayuda de TI de **Logística Pacífico S.A.S.** (empresa ficticia), en **Supabase (PostgreSQL)**.
La automatización de n8n y el servidor MCP trabajan sobre esta misma base: lo que entra por correo se consulta y se gestiona desde Claude Desktop.

## Archivos

| Archivo | Qué hace | Cuándo se corre |
|---|---|---|
| `01_esquema.sql` | Tablas, reglas automáticas (triggers), funciones y vistas | Una vez, en la base vacía |
| `02_seguridad.sql` | Cierra la API pública de Supabase (RLS y permisos) | Una vez, después del 01 |
| `03_datos_prueba.sql` | 3 técnicos, 13 soluciones y 35 tickets ficticios | Una vez, después del 02 |
| `04_datos_demo.sql` | 4 tickets "frescos" que vencen en las próximas horas | Justo antes de la sustentación |
| `05_indicadores.sql` | Consultas de los 4 indicadores | Cuando se quiera ver el reporte |
| `tickets_prueba.csv` | Los 35 tickets en CSV, para revisarlos fácil | — |

**Cómo cargarla:** en Supabase, *SQL Editor* → pegar cada archivo en orden (01, 02, 03) → *Run*.

## Modelo de datos

```mermaid
erDiagram
    tecnicos ||--o{ tickets : "atiende"
    base_conocimiento ||--o{ tickets : "resuelve"
    tickets ||--o{ historial_ticket : "registra cambios"
    tickets ||--o{ bitacora_agente : "decisiones del agente"

    tecnicos {
        smallint id PK
        text nombre
        text correo UK
        text_arr especialidades
        boolean activo
    }
    base_conocimiento {
        smallint id PK
        text categoria
        text titulo
        text palabras_clave
        text pasos
        int veces_usada
    }
    tickets {
        int id PK
        text radicado UK "TI-0001 (generado)"
        timestamptz fecha_creacion
        text solicitante
        text correo_solicitante
        text area
        text descripcion
        text categoria "hardware|software|red|accesos|otro"
        text prioridad "alta|media|baja"
        text estado "abierto|en_curso|en_espera|resuelto|cerrado"
        boolean escalado
        smallint id_tecnico FK
        smallint id_solucion FK
        boolean resuelto_con_kb
        timestamptz fecha_limite "calculada"
        timestamptz fecha_primera_respuesta
        timestamptz fecha_resolucion
    }
    historial_ticket {
        bigint id PK
        int id_ticket FK
        timestamptz fecha
        text estado_anterior
        text estado_nuevo
        text nota
        text autor
    }
    bitacora_agente {
        bigint id PK
        int id_ticket FK
        timestamptz fecha
        text entrada
        jsonb salida
        text categoria
        text prioridad
        boolean escalado
        text motivo
        numeric confianza
    }
```

## Diccionario de datos

### `tickets`
| Campo | Tipo | Descripción |
|---|---|---|
| `id` | integer | Identificador interno (automático) |
| `radicado` | text | Número visible para el usuario: `TI-0001`, `TI-0002`… Se genera solo a partir del `id` |
| `fecha_creacion` | timestamptz | Cuándo entró la solicitud |
| `solicitante`, `correo_solicitante`, `area` | text | Quién pide. El correo se valida con una expresión regular |
| `asunto`, `descripcion` | text | Lo que escribió el usuario (descripción de 10 a 4000 caracteres) |
| `canal` | text | `correo`, `formulario` o `claude` |
| `categoria` | text | `hardware`, `software`, `red`, `accesos`, `otro` (la pone el agente) |
| `prioridad` | text | `alta`, `media`, `baja` (la pone el agente) |
| `estado` | text | `abierto` → `en_curso` → `en_espera` → `resuelto` / `cerrado` |
| `escalado`, `motivo_escalamiento` | boolean, text | Si el caso lo debe atender una persona y por qué |
| `id_tecnico` | FK → tecnicos | Técnico asignado (el de la categoría con menos tickets abiertos) |
| `id_solucion`, `resuelto_con_kb` | FK, boolean | Solución de la base de conocimiento que resolvió el ticket |
| `fecha_limite` | timestamptz | Creación + 4 h (alta), 24 h (media) o 72 h (baja). La calcula un trigger |
| `fecha_primera_respuesta` | timestamptz | La primera vez que el ticket sale de `abierto` (trigger) |
| `fecha_resolucion` | timestamptz | Cuando pasa a `resuelto` o `cerrado` (trigger) |
| `alerta_enviada_en` | timestamptz | Evita que el flujo de alertas mande el mismo aviso dos veces |

### Otras tablas
- **`tecnicos`**: los 3 técnicos de TI y las categorías que atiende cada uno (`especialidades`).
- **`base_conocimiento`**: 13 soluciones con sus pasos. `palabras_clave` se usa para buscar (minúsculas, sin tildes, separadas por coma).
- **`historial_ticket`**: cada cambio de estado, con nota y autor (`sistema`, `agente`, `tecnico`, `claude`). Se llena solo con un trigger.
- **`bitacora_agente`**: cada decisión del agente de IA (entrada, JSON de salida, categoría, prioridad, escalamiento y motivo). La llena el agente.

## Funciones para el agente y el servidor MCP

Toda la lógica de negocio está en la base, así n8n, el agente y el MCP usan las mismas reglas:

| Función | Uso |
|---|---|
| `crear_ticket(solicitante, correo, area, asunto, descripcion, canal)` | Registra el ticket y devuelve `id` y `radicado` |
| `clasificar_ticket(id, categoria, prioridad, escalar, motivo, id_solucion)` | Guarda la clasificación, asigna técnico (o resuelve con la base de conocimiento) y devuelve los datos para los correos |
| `buscar_solucion(texto)` | Las 3 soluciones con más palabras clave en común con el texto |
| `actualizar_estado(radicado, estado, nota, autor)` | Cambia el estado y deja historial |
| `asignar_tecnico(categoria)` | Técnico de esa categoría con menos tickets abiertos |

Vistas útiles para consultar: `v_tickets_detalle` (tickets con el nombre del técnico y si están en tiempo), `v_tickets_por_vencer` y `v_indicadores`.

**Reglas del caso que se cumplen en el código, no en el prompt:**
1. Si la descripción menciona *contraseña*, *clave* o *password*, el ticket **siempre se escala** a un técnico y nunca se responde con la base de conocimiento (`clasificar_ticket`).
2. Un ticket de **prioridad alta** nunca se resuelve automáticamente: siempre queda asignado a un técnico (`clasificar_ticket`).
3. El agente o Claude **no pueden cerrar un ticket de prioridad alta**: `actualizar_estado(..., 'cerrado', ..., 'agente' | 'claude')` devuelve error.

## Indicadores

Con los datos de prueba (los valores cambian a medida que entran tickets):

| Indicador | Vista | Valor con los datos de prueba |
|---|---|---|
| Tiempo promedio de primera respuesta | `v_ind_primera_respuesta` | 2,6 h (alta 0,6 h · media 1,8 h · baja 6,3 h) |
| Tickets atendidos a tiempo | `v_ind_cumplimiento` | 75 % (alta 50 % · media 77 % · baja 100 %) |
| Tickets por categoría | `v_ind_por_categoria` | software 11 · hardware 9 · accesos 6 · red 6 · otro 3 |
| Resueltos con la base de conocimiento | `v_ind_base_conocimiento` | 8 de 35 (22,9 %) |

"A tiempo" significa que el ticket quedó resuelto o cerrado antes de su fecha límite.

## Datos de prueba

Todos los datos son **inventados** (Ley 1581 de 2012). Los correos usan el dominio `.test`, que no existe.
Los 5 primeros tickets son exactamente los de la muestra del enunciado; los otros 30 cubren todas las categorías, prioridades y estados, incluidos tickets escalados por contraseña, tickets resueltos con la base de conocimiento y tickets que se atendieron fuera de tiempo.

Los correos de los técnicos son alias de la mesa (`proyectofinalsda+tecnico1@gmail.com`, etc.): las notificaciones llegan a la misma bandeja. Si prefieren recibirlas en sus correos, usen las líneas comentadas al final de `03_datos_prueba.sql`.
