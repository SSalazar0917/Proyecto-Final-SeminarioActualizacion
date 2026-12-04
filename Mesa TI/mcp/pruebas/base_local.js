// =====================================================================
//  Base de datos LOCAL de prueba (sin Supabase)
//
//  Levanta un PostgreSQL en memoria con los scripts de datos/ (01 a 04) y lo
//  deja escuchando en 127.0.0.1:54329. Sirve para probar el servidor MCP en el
//  Inspector o en Claude Desktop sin la contraseña de Supabase.
//  Los cambios se pierden al cerrarla (Ctrl + C).
//
//  Uso:  npm run base-local
//  Y en mcp/.env:
//    DATABASE_URL=postgresql://postgres:postgres@127.0.0.1:54329/postgres
//    DATABASE_SSL=false
//    DB_POOL_MAX=1
// =====================================================================

import { PGlite } from '@electric-sql/pglite';
import { PGLiteSocketServer } from '@electric-sql/pglite-socket';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const DATOS = join(dirname(fileURLToPath(import.meta.url)), '..', '..', 'datos');
const PUERTO = 54329;

const db = await PGlite.create();
for (const archivo of ['01_esquema.sql', '02_seguridad.sql', '03_datos_prueba.sql', '04_datos_demo.sql']) {
  await db.exec(readFileSync(join(DATOS, archivo), 'utf8'));
}
const servidor = new PGLiteSocketServer({ db, port: PUERTO, host: '127.0.0.1' });
await servidor.start();

console.log(`Base local lista en 127.0.0.1:${PUERTO} con los datos de prueba y de la demo.`);
console.log('Déjala abierta mientras usas el Inspector o Claude Desktop. Ctrl + C para cerrarla.');

process.on('SIGINT', async () => {
  await servidor.stop();
  await db.close();
  process.exit(0);
});
