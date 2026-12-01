-- =====================================================================
--  02_seguridad.sql — cerrar la API pública de Supabase
--
--  Supabase publica automáticamente las tablas y funciones del esquema
--  "public" por su API REST, y cualquiera con la "anon key" podría leerlas.
--  Nuestro sistema NO usa esa API: n8n y el servidor MCP se conectan
--  directo a Postgres. Por eso cerramos todo lo demás:
--    · RLS activado y sin políticas → la API REST no devuelve ni modifica filas.
--    · Se quita el permiso de ejecutar nuestras funciones a anon/authenticated.
--  El usuario "postgres" (el que usan n8n y el MCP) no se ve afectado.
-- =====================================================================

alter table tecnicos          enable row level security;
alter table base_conocimiento enable row level security;
alter table tickets           enable row level security;
alter table historial_ticket  enable row level security;
alter table bitacora_agente   enable row level security;

do $$
declare
  r text;
begin
  foreach r in array array['anon', 'authenticated'] loop
    if exists (select 1 from pg_roles where rolname = r) then
      execute format('revoke all on all tables    in schema public from %I', r);
      execute format('revoke all on all functions in schema public from %I', r);
      execute format('revoke all on all sequences in schema public from %I', r);
    end if;
  end loop;
end $$;

revoke execute on all functions in schema public from public;
