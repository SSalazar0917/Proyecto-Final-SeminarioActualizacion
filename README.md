# Mesa de ayuda de TI con agente de IA, n8n y MCP

**Proyecto final · Seminario de Actualización** · Caso 1: Mesa de ayuda de TI de **Logística Pacífico S.A.S.** (empresa ficticia; todos los datos son de prueba).

Los empleados reportan sus problemas de TI por correo. El sistema radica cada solicitud y un **agente de IA** la clasifica y prioriza. Si hay una solución conocida, la responde sola; si no, la asigna al técnico con menos carga y avisa antes de que se venza. Los técnicos gestionan los tickets desde **Claude Desktop** en lenguaje natural, gracias a un **servidor MCP**.

## Equipo y roles

| Integrante | Rol | Carpetas |
|---|---|---|
| Sebastián Salazar | Datos (Supabase) y automatización (n8n) | `Mesa TI/datos/`, `Mesa TI/automatizacion/` |
| Luis Fernando Caicedo | Agente de IA, seguridad y servidor MCP | `Mesa TI/agente/`, `Mesa TI/seguridad/`, `Mesa TI/mcp/` |
| Víctor | Despliegue e integración: instala y configura el sistema completo en su equipo (n8n, credenciales, servidor MCP, Claude Desktop), hace las pruebas de punta a punta y las capturas | [`Mesa TI/GUIA_INSTALACION.md`](Mesa%20TI/GUIA_INSTALACION.md), capturas en `seguridad/` y `mcp/` |

## Arquitectura

```mermaid
flowchart LR
    U[Empleado] -->|correo| G[Gmail de la mesa]
    G --> N1[n8n · Flujo 01<br/>recepción]
    N1 -->|crear_ticket| DB[(Supabase<br/>PostgreSQL)]
    N1 --> AG[Agente IA<br/>Gemini + 3 herramientas]
    AG -->|consultas| DB
    AG --> V[Validación en código]
    V -->|clasificar_ticket| DB
    V -->|bitácora| DB
    N1 -->|respuesta, confirmación,<br/>aviso al técnico| G
    N2[n8n · Flujo 02<br/>alertas cada 15 min] -->|v_tickets_por_vencer| DB
    N2 -->|alerta| T[Técnico]
    T --> CD[Claude Desktop]
    CD <-->|stdio| MCP[Servidor MCP<br/>Node.js · 6 herramientas]
    MCP -->|funciones y vistas| DB
```

| Componente | Tecnología | Documentación |
|---|---|---|
| Base de datos: tablas, reglas, funciones, indicadores | Supabase (PostgreSQL) | [`Mesa TI/datos/README.md`](Mesa%20TI/datos/README.md) |
| Canal y automatización: correo, radicado, notificaciones, alertas | n8n + Gmail | [`Mesa TI/automatizacion/README.md`](Mesa%20TI/automatizacion/README.md) |
| Agente de IA: clasifica, prioriza, busca solución, escala, bitácora | n8n AI Agent + Google Gemini | [`Mesa TI/agente/README.md`](Mesa%20TI/agente/README.md) |
| Servidor MCP: consultar y gestionar tickets desde Claude | Node.js + `@modelcontextprotocol/sdk` + zod | [`Mesa TI/mcp/README.md`](Mesa%20TI/mcp/README.md) |
| Seguridad: matriz de exposición y prueba de inyección | — | [`Mesa TI/seguridad/`](Mesa%20TI/seguridad/) |

**Idea central:** la lógica del negocio vive en la base de datos (funciones SQL). n8n, el agente y el servidor MCP solo llaman esas funciones. Por eso las reglas críticas se cumplen aunque el modelo de IA se equivoque:
- Lo que tenga que ver con contraseñas siempre lo atiende un técnico.
- Un ticket de prioridad alta nunca se resuelve solo.
- Ni el agente ni Claude pueden cerrar un ticket de prioridad alta.

## Instalación y ejecución (en este orden)

Guía completa, paso a paso y con casillas para marcar: [`Mesa TI/GUIA_INSTALACION.md`](Mesa%20TI/GUIA_INSTALACION.md).

1. **Datos:** en Supabase → *SQL Editor*, ejecutar en orden `Mesa TI/datos/01_esquema.sql`, `02_seguridad.sql` y `03_datos_prueba.sql`. Antes de la demo, `04_datos_demo.sql`.
2. **n8n:** importar `Mesa TI/automatizacion/02_alertas_vencimiento.json` y crear las credenciales de Postgres y Gmail (pasos en `automatizacion/README.md`).
3. **Agente:** importar `Mesa TI/agente/flujo_con_agente.json` en lugar del flujo 01 original, crear la credencial de Gemini y asignar las credenciales (pasos en `agente/README.md`). Para probarlo sin correo está `agente/flujo_prueba_agente.json`.
4. **Servidor MCP:** en `Mesa TI/mcp`, `npm install`, crear `.env` desde `.env.example`, probar con `npm test` y con el MCP Inspector, y registrarlo en Claude Desktop (pasos en `mcp/README.md`).

Ninguna clave va en el repositorio. Viven en las credenciales cifradas de n8n y en `Mesa TI/mcp/.env`, que está en `.gitignore`.

## Reporte de indicadores

Calculados con `Mesa TI/datos/05_indicadores.sql` sobre los **35 tickets de prueba** (`03_datos_prueba.sql`, noviembre de 2026).

> ⚠️ Estos valores se calcularon localmente con los mismos scripts. **Falta reemplazarlos por la captura del SQL Editor de Supabase** después de la demo, porque los tickets que entren en vivo los cambian.

| Indicador | Total | Alta | Media | Baja |
|---|---|---|---|---|
| Tiempo promedio de primera respuesta | **2,64 h** (32 tickets) | 0,59 h | 1,85 h | 6,26 h |
| Tickets atendidos a tiempo | **75,0 %** (21 de 28) | 50,0 % (4 de 8) | 76,9 % (10 de 13) | 100 % (7 de 7) |
| Resueltos con la base de conocimiento | **22,9 %** (8 de 35) | | | |

| Categoría | Tickets | % |
|---|---|---|
| Software | 11 | 31,4 % |
| Hardware | 9 | 25,7 % |
| Accesos | 6 | 17,1 % |
| Red | 6 | 17,1 % |
| Otro | 3 | 8,6 % |

**Lectura:** la prioridad alta tiene la peor tasa de cumplimiento (50 %) porque su plazo es de solo 4 horas. Eso justifica las alertas de vencimiento cada 15 minutos y que el agente detecte incidentes masivos para subir la prioridad desde el primer momento.

## Bitácora de uso de IA

| Parte | Herramienta de IA | Uso | Revisión humana |
|---|---|---|---|
| Datos y automatización | Claude (Anthropic) | Apoyo en el esquema SQL, los datos de prueba, los flujos de n8n y su documentación | Sebastián revisó, probó e integró el resultado |
| Agente y seguridad | Claude (Anthropic), en Claude Code | Apoyo en el flujo del agente, el prompt del sistema, la validación en código, la matriz de exposición y la prueba de inyección | Luis revisó, probó e integró el resultado |
| Servidor MCP | Claude (Anthropic), en Claude Code | Apoyo en el servidor, sus pruebas automáticas y la documentación | Luis revisó, probó e integró el resultado |
| Despliegue y pruebas | Claude (Anthropic) | Apoyo en la guía de instalación | Víctor siguió la guía, configuró y probó el sistema en su equipo |
| En ejecución | Google Gemini (`gemini-3-flash-preview`) | Es el modelo del agente que clasifica las solicitudes en producción | Sus decisiones quedan en `bitacora_agente` y pasan por la validación en código |

## Video

_(Enlace al video de 3 minutos: correo que entra → confirmación con radicado → aviso al técnico → Claude Desktop consulta y cambia el estado → indicadores.)_

## Estado

Ver [`Mesa TI/PENDIENTES.md`](Mesa%20TI/PENDIENTES.md) para lo que falta antes de la entrega.
