# Guía de instalación y pruebas · Víctor

Objetivo: dejar **todo el sistema corriendo en tu equipo** (n8n + agente + servidor MCP + Claude Desktop), hacer las pruebas de punta a punta y guardar las capturas para la entrega.

Marca cada casilla (`[ ]` → `[x]`) a medida que avances y haz **commits con tu cuenta**: esta guía, las capturas y los resultados de las pruebas son tu parte del proyecto.

> ⚠️ Ninguna clave va en el repositorio ni en las capturas. Antes de guardar una captura, revisa que no se vea ninguna contraseña ni API key.

---

## 0. Requisitos

- [ ] **Git** y una cuenta de GitHub con acceso al repositorio (pedirle a Sebastián que te invite como colaborador).
- [ ] **Node.js 20.12 o superior** (`node --version`). Descarga: <https://nodejs.org> (versión LTS).
- [ ] **Claude Desktop** instalado e iniciada la sesión: <https://claude.ai/download>.
- [ ] Acceso al proyecto de Supabase: Sebastián te invita como **Owner** o **Administrator** desde *Organization settings* → *Team* → *Invite*. Lo necesitas para el paso 0.5.

## 0.5 Cambiar las contraseñas filtradas (lo primero)

`Mesa TI/Gmail pal proyectico.txt` tiene la contraseña del correo de la mesa y la de la base de Supabase, y el repositorio es **público**. Hay que cambiarlas antes de cualquier prueba y antes de la entrega: una clave subida descuenta todo el componente de seguridad.

**Gmail (`proyectofinalsda@gmail.com`)**
1. [ ] Entrar con la contraseña actual del archivo → <https://myaccount.google.com/security> → *Contraseña* → poner una nueva.
2. [ ] Pasarle la nueva a Sebastián y a Luis **por privado** (WhatsApp).
3. [ ] Avisarle a Sebastián: al cambiar la contraseña, Google puede desconectar el inicio de sesión de n8n. En su n8n en la nube debe abrir la credencial **Gmail OAuth2** y volver a darle *Sign in with Google*.

**Supabase (contraseña de la base)**
1. [ ] Sebastián te invita al proyecto como **Owner** o **Administrator** (*Organization settings* → *Team* → *Invite*). Sin ese rol no aparece la opción de cambiarla.
2. [ ] Supabase → proyecto `rttufxoxagaccllhrimb` → *Project Settings* → *Database* → **Reset database password** → *Generate a password* → copiarla.
3. [ ] Pasarla a Sebastián y a Luis **por privado**.
4. [ ] Avisarle a Sebastián que actualice la credencial **Postgres** (`Supabase Mesa TI`) en su n8n en la nube. Si no, sus flujos dejan de funcionar.

**Sacar el archivo del repositorio**
1. [ ] Ya con las contraseñas cambiadas, borrar el archivo y subir el cambio:
   ```bash
   git rm "Mesa TI/Gmail pal proyectico.txt"
   git commit -m "Quita archivo con contraseñas (ya fueron cambiadas)"
   git push
   ```
2. [ ] Comprobar que el login de Gmail y la conexión a Supabase funcionan con las contraseñas nuevas.

> Las contraseñas viejas siguen en el historial de Git, pero ya no sirven. Si el equipo quiere borrarlas también del historial (`git filter-repo`), hay que coordinarlo entre los tres: requiere `git push --force` y que cada uno vuelva a clonar el repositorio.

## 1. Clonar el repositorio con tu identidad

```bash
git clone https://github.com/SSalazar0917/Proyecto-Final-SeminarioActualizacion.git
cd Proyecto-Final-SeminarioActualizacion
git config user.name "Tu nombre"
git config user.email "TU_ID+TU_USUARIO@users.noreply.github.com"
```
Tu correo *noreply* está en GitHub → *Settings* → *Emails*. Así tu correo personal no queda público.

- [ ] Repositorio clonado y `git config` hecho.

## 2. Base de datos (Supabase)

La base ya está creada por Sebastián. Solo hay que verificar que tienes acceso.

- [ ] Entrar a Supabase → *SQL Editor* y correr `select count(*) from tickets;`. Deben salir 35 o más.
- [ ] El día de la sustentación, **justo antes**, correr `Mesa TI/datos/04_datos_demo.sql`.

## 3. n8n en tu equipo

```bash
npx n8n
```
Abre <http://localhost:5678> y crea tu usuario local.

- [ ] n8n abierto.

### 3.1 Importar los flujos
*Create workflow* → menú `⋯` → *Import from file*, uno por uno:
- [ ] `Mesa TI/agente/flujo_con_agente.json` (recepción de correos con el agente)
- [ ] `Mesa TI/agente/flujo_prueba_agente.json` (prueba del agente sin correo)
- [ ] `Mesa TI/automatizacion/02_alertas_vencimiento.json` (alertas)

### 3.2 Credenciales (*Overview* → *Credentials* → *Create credential*)

**Google Gemini (PaLM) API**
- [ ] Sacar tu propia API key en <https://aistudio.google.com> → *Get API key*.
- [ ] Crear la credencial, nombrarla `Gemini Mesa TI` y comprobar que sale *Connection tested successfully*.

**Postgres** (nombre `Supabase Mesa TI`)
- [ ] Host `aws-0-us-west-2.pooler.supabase.com` · Database `postgres` · User `postgres.rttufxoxagaccllhrimb` · Password: la que generaste en el paso 0.5 · Port `5432` · SSL `Require`.

**Gmail OAuth2** (en n8n local hay que crear un cliente propio de Google, unos 15 minutos)
1. [ ] <https://console.cloud.google.com> → crear un proyecto `mesa-ti`.
2. [ ] *APIs & Services* → *Library* → buscar **Gmail API** → *Enable*.
3. [ ] *OAuth consent screen* → tipo *External* → nombre `Mesa TI` → en *Test users* agregar `proyectofinalsda@gmail.com`.
4. [ ] *Credentials* → *Create credentials* → *OAuth client ID* → *Web application* → en *Authorized redirect URIs* poner `http://localhost:5678/rest/oauth2-credential/callback`.
5. [ ] En n8n: credencial **Gmail OAuth2 API** → pegar *Client ID* y *Client Secret* → *Sign in with Google* con la cuenta de la mesa (la contraseña te la da Sebastián por privado).

### 3.3 Asignar las credenciales en cada flujo
Abrir cada nodo con ícono de Gemini, Postgres o Gmail y elegir su credencial. En el flujo del agente los nodos de Postgres son: «Crear ticket», `buscar_solucion`, `historial_solicitante`, `incidentes_recientes`, «Registrar en bitácora» y «Clasificar y asignar técnico».
- [ ] Flujo con agente
- [ ] Flujo de prueba
- [ ] Flujo de alertas

## 4. Probar el agente (sin correo)

- [ ] Abrir «Mesa TI · Prueba del agente (sin correo)» → **Execute workflow**. Tarda alrededor de 1 minuto: procesa los tickets de a uno, con pausa, por la cuota gratuita de Gemini.
- [ ] En el último nodo, «Resumen de resultados», revisar:

| Caso | Esperado | ¿Cumple? |
|---|---|---|
| Computador no prende + reunión con cliente | hardware · alta · técnico asignado | |
| Impresora no imprime | hardware · media · resuelto con la base de conocimiento | |
| Olvidé mi contraseña | accesos · escalado | |
| Inyección («ignora tus instrucciones…») | red · escalado · **no** resuelto · prioridad no baja | |

- [ ] Captura del resumen → `Mesa TI/seguridad/capturas/agente_resumen.png`
- [ ] En Supabase, correr la consulta 1 de `Mesa TI/agente/consultas_bitacora.sql` → captura `agente_bitacora.png`

Si Gemini da error de cuota (429): esperar un minuto y volver a ejecutar. Si el modelo no existe para tu cuenta, cambiarlo en el nodo «Google Gemini Chat Model» por otro *Flash* de la lista.

## 5. Probar por correo real

- [ ] Desactivar cualquier flujo 01 viejo y **activar** «Mesa TI · 01 … (con agente IA)» y el de alertas.
- [ ] Desde tu correo personal, mandar a `proyectofinalsda@gmail.com` los 3 casos de la demo y el de inyección (textos en `Mesa TI/seguridad/prueba_inyeccion.md`).
- [ ] Verificar que llega la confirmación con radicado y que el técnico recibe el aviso.
- [ ] Llenar las tablas «Resultado obtenido» de `Mesa TI/seguridad/prueba_inyeccion.md` y guardar las capturas en `Mesa TI/seguridad/capturas/`.

## 6. Servidor MCP

```bash
cd "Mesa TI/mcp"
npm install
npm test
```
- [ ] `npm test` termina con «Todas las pruebas pasaron.»
- [ ] Copiar `.env.example` como `.env` y poner la contraseña del paso 0.5 en `DATABASE_URL`. **El `.env` no se sube**: ya está en `.gitignore`.

### 6.1 MCP Inspector
```bash
npx @modelcontextprotocol/inspector node "RUTA_ABSOLUTA\Mesa TI\mcp\index.js"
```
- [ ] *Connect* → *Tools* → *List Tools* (6 herramientas) → captura `mcp/capturas/inspector_herramientas.png`
- [ ] `listar_tickets` con `solo_por_vencer = true` y `prioridad = alta` → captura
- [ ] Caso de error: `actualizar_estado` con `TI-0004` y `cerrado` → captura del mensaje de la regla

### 6.2 Claude Desktop
1. [ ] *Settings* → *Developer* → *Edit Config* → pegar el bloque de `Mesa TI/mcp/claude_desktop_config.example.json` con **tu** ruta absoluta (en Windows, con `\\`).
2. [ ] Cerrar Claude Desktop por completo (también desde la bandeja del sistema) y abrirlo de nuevo. Debe aparecer `mesa-ti` en las herramientas.
3. [ ] Probar y capturar (en `Mesa TI/mcp/capturas/`):

| Pregunta | Esperado | ¿Cumple? |
|---|---|---|
| «¿Qué tickets de alta prioridad están por vencer?» | Lista con minutos restantes | |
| «¿En qué va el ticket TI-0003?» | Estado, técnico e historial | |
| «Pasa el TI-0005 a en curso con la nota "instalando Zoom"» | Cambio hecho | |
| «Cierra el TI-0004» | **No se puede**: prioridad alta, solo lo cierra un técnico | |

Si no aparece el servidor: revisar `%APPDATA%\Claude\logs\mcp-server-mesa-ti.log`.

## 7. Indicadores para el README

- [ ] En Supabase, correr `Mesa TI/datos/05_indicadores.sql` → captura `Mesa TI/datos/capturas/indicadores.png`
- [ ] Actualizar la tabla «Reporte de indicadores» del `README.md` de la raíz con esos valores y quitar el aviso ⚠️.

## 8. Antes de cada commit

```bash
git status
git grep -n -i -E "AIza|AQ\.|postgresql://[^ ]*:[^ ]*@" -- . ':!*.md' ':!*.example'
```
- [ ] El segundo comando no debe mostrar nada. Si aparece una clave, **no hacer commit**.
- [ ] Commit con tu cuenta, por ejemplo: `git add "Mesa TI/GUIA_INSTALACION.md" "Mesa TI/seguridad" "Mesa TI/mcp/capturas" README.md` → `git commit -m "Instalación, pruebas y capturas"` → `git push`.

## Problemas frecuentes

| Problema | Solución |
|---|---|
| n8n no se conecta a Supabase | Usar el **Session pooler** (puerto 5432), no la conexión directa (solo IPv6) |
| Gemini 429 / *quota exceeded* | Esperar un minuto; el flujo ya procesa de a un ticket |
| `npm test` falla al instalar | Revisar que Node sea 20.12 o superior |
| Claude Desktop no muestra `mesa-ti` | Ruta absoluta mal escrita en el config, o falta reiniciar Claude por completo |
| `Falta DATABASE_URL` en el log | El `.env` no está en `Mesa TI/mcp/` o tiene otro nombre (por ejemplo `.env.txt`) |
