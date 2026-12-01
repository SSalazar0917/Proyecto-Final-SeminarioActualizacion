-- =====================================================================
--  Mesa de ayuda de TI · Logística Pacífico S.A.S. (empresa ficticia)
--  01_esquema.sql — tablas, reglas y funciones
--  Ejecutar en Supabase: SQL Editor → pegar → Run (en una base vacía)
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Tablas
-- ---------------------------------------------------------------------

create table tecnicos (
  id             smallint generated always as identity primary key,
  nombre         text    not null,
  correo         text    not null unique,
  especialidades text[]  not null,                 -- categorías que atiende
  activo         boolean not null default true
);

create table base_conocimiento (
  id             smallint generated always as identity primary key,
  categoria      text not null check (categoria in ('hardware','software','red','accesos','otro')),
  titulo         text not null,
  palabras_clave text not null,                    -- separadas por coma, en minúscula y sin tildes
  pasos          text not null,
  veces_usada    integer not null default 0
);

create table tickets (
  id                      integer generated always as identity primary key,
  radicado                text generated always as (
                            'TI-' || case when id < 10000 then lpad(id::text, 4, '0') else id::text end
                          ) stored unique,
  fecha_creacion          timestamptz not null default now(),
  solicitante             text not null check (char_length(solicitante) between 2 and 120),
  correo_solicitante      text not null check (correo_solicitante ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  area                    text not null default 'No indicada',
  asunto                  text,
  descripcion             text not null check (char_length(descripcion) between 10 and 4000),
  canal                   text not null default 'correo' check (canal in ('correo','formulario','claude')),
  categoria               text check (categoria in ('hardware','software','red','accesos','otro')),
  prioridad               text check (prioridad in ('alta','media','baja')),
  estado                  text not null default 'abierto'
                          check (estado in ('abierto','en_curso','en_espera','resuelto','cerrado')),
  escalado                boolean not null default false,
  motivo_escalamiento     text,
  id_tecnico              smallint references tecnicos(id),
  id_solucion             smallint references base_conocimiento(id),
  resuelto_con_kb         boolean not null default false,
  fecha_limite            timestamptz,            -- la calcula el trigger según la prioridad
  fecha_primera_respuesta timestamptz,
  fecha_resolucion        timestamptz,
  alerta_enviada_en       timestamptz             -- evita mandar la misma alerta dos veces
);

create index tickets_estado_idx    on tickets (estado);
create index tickets_prioridad_idx on tickets (prioridad);
create index tickets_limite_idx    on tickets (fecha_limite);

create table historial_ticket (
  id              bigint generated always as identity primary key,
  id_ticket       integer not null references tickets(id) on delete cascade,
  fecha           timestamptz not null default now(),
  estado_anterior text,
  estado_nuevo    text not null,
  nota            text,
  autor           text not null default 'sistema'   -- sistema | agente | tecnico | claude
);

create table bitacora_agente (
  id          bigint generated always as identity primary key,
  id_ticket   integer references tickets(id) on delete cascade,
  fecha       timestamptz not null default now(),
  entrada     text,          -- texto que recibió el agente
  salida      jsonb,         -- JSON que devolvió
  categoria   text,
  prioridad   text,
  escalado    boolean,
  motivo      text,
  confianza   numeric(3,2),  -- 0.00 a 1.00, si el agente la reporta
  modelo      text
);

-- ---------------------------------------------------------------------
-- 2. Reglas automáticas (triggers)
-- ---------------------------------------------------------------------

-- Horas de atención por prioridad: alta 4 h, media 24 h, baja 72 h
create function horas_atencion(p_prioridad text) returns integer
language sql immutable as $$
  select case p_prioridad when 'alta' then 4 when 'media' then 24 when 'baja' then 72 end
$$;

create function tickets_antes_de_guardar() returns trigger
language plpgsql as $$
begin
  -- fecha límite: se recalcula si cambia la prioridad
  if new.prioridad is not null
     and (tg_op = 'INSERT' or new.prioridad is distinct from old.prioridad) then
    new.fecha_limite := new.fecha_creacion + make_interval(hours => horas_atencion(new.prioridad));
    new.alerta_enviada_en := null;
  end if;

  if tg_op = 'UPDATE' and new.estado is distinct from old.estado then
    -- primera respuesta: la primera vez que el ticket sale de "abierto"
    if old.estado = 'abierto' and new.fecha_primera_respuesta is null then
      new.fecha_primera_respuesta := now();
    end if;
    -- resolución
    if new.estado in ('resuelto','cerrado') and new.fecha_resolucion is null then
      new.fecha_resolucion := now();
    elsif new.estado in ('abierto','en_curso','en_espera') then
      new.fecha_resolucion := null;   -- se reabrió
    end if;
  end if;
  return new;
end $$;

create trigger tickets_antes_de_guardar
before insert or update on tickets
for each row execute function tickets_antes_de_guardar();

-- Historial: se registra la creación y cada cambio de estado
create function tickets_registrar_historial() returns trigger
language plpgsql as $$
begin
  if tg_op = 'INSERT' then
    insert into historial_ticket (id_ticket, estado_anterior, estado_nuevo, nota, autor)
    values (new.id, null, 'abierto', 'Ticket creado por ' || new.canal, 'sistema');
  elsif new.estado is distinct from old.estado then
    insert into historial_ticket (id_ticket, estado_anterior, estado_nuevo, nota, autor)
    values (new.id, old.estado, new.estado,
            current_setting('mesa.nota', true),
            coalesce(nullif(current_setting('mesa.autor', true), ''), 'sistema'));
  end if;
  return null;
end $$;

create trigger tickets_registrar_historial
after insert or update of estado on tickets
for each row execute function tickets_registrar_historial();

-- ---------------------------------------------------------------------
-- 3. Funciones que usan n8n, el agente y el servidor MCP
-- ---------------------------------------------------------------------

-- 3.1 Crear ticket → devuelve el radicado
create function crear_ticket(
  p_solicitante text, p_correo text, p_area text, p_asunto text,
  p_descripcion text, p_canal text default 'correo'
) returns table (id integer, radicado text, solicitante text, correo_solicitante text,
                 area text, asunto text, descripcion text)
language sql as $$
  insert into tickets (solicitante, correo_solicitante, area, asunto, descripcion, canal)
  values (trim(p_solicitante), lower(trim(p_correo)),
          coalesce(nullif(trim(p_area), ''), 'No indicada'),
          nullif(trim(p_asunto), ''), trim(p_descripcion), coalesce(p_canal, 'correo'))
  returning id, radicado, solicitante, correo_solicitante, area, asunto, descripcion
$$;

-- 3.2 Técnico con menos carga entre los que atienden la categoría
create function asignar_tecnico(p_categoria text) returns smallint
language sql stable as $$
  select t.id
  from tecnicos t
  left join tickets k
         on k.id_tecnico = t.id and k.estado in ('abierto','en_curso','en_espera')
  where t.activo
  group by t.id, t.especialidades
  order by (p_categoria = any (t.especialidades)) desc, count(k.id), t.id
  limit 1
$$;

-- 3.3 Buscar en la base de conocimiento (cuenta cuántas palabras clave aparecen)
create function sin_tildes(p text) returns text
language sql immutable as $$
  select translate(lower(coalesce(p, '')), 'áéíóúüñ', 'aeiouun')
$$;

create function buscar_solucion(p_texto text)
returns table (id smallint, categoria text, titulo text, pasos text, coincidencias integer)
language sql stable as $$
  select b.id, b.categoria, b.titulo, b.pasos, count(*)::integer as coincidencias
  from base_conocimiento b
  cross join lateral unnest(string_to_array(b.palabras_clave, ',')) as k(palabra)
  where trim(k.palabra) <> ''
    and sin_tildes(p_texto) like '%' || trim(k.palabra) || '%'
  group by b.id
  order by coincidencias desc, b.id
  limit 3
$$;

-- 3.4 Guardar la clasificación del agente, asignar técnico y devolver todo
--     lo que n8n necesita para los correos.
--     Reglas de seguridad del caso, aplicadas en código (no en el prompt):
--       · Si la solicitud habla de contraseñas/claves → siempre se escala y
--         nunca se responde con la base de conocimiento.
--       · Si el agente escala, o la prioridad es alta, no se usa solución
--         automática: el ticket queda asignado a un técnico.
create function clasificar_ticket(
  p_id integer, p_categoria text, p_prioridad text,
  p_escalar boolean default false, p_motivo text default null,
  p_id_solucion smallint default null
) returns table (
  id integer, radicado text, solicitante text, correo_solicitante text, asunto text,
  descripcion text, categoria text, prioridad text, estado text, escalado boolean,
  motivo_escalamiento text, resuelto_con_kb boolean, horas_atencion integer,
  fecha_limite_texto text, tecnico_nombre text, tecnico_correo text,
  solucion_titulo text, solucion_pasos text
)
language plpgsql as $$
declare
  v_desc     text;
  v_escalar  boolean := coalesce(p_escalar, false);
  v_motivo   text    := p_motivo;
  v_solucion smallint := p_id_solucion;
begin
  select t.descripcion into v_desc from tickets t where t.id = p_id;
  if not found then
    raise exception 'No existe el ticket con id %', p_id;
  end if;

  if sin_tildes(v_desc) ~ '(contrasena|password|clave)' then
    v_escalar := true;
    v_motivo  := concat_ws(' · ', nullif(v_motivo, ''),
                 'Regla de seguridad: los cambios de contraseña siempre los atiende un técnico');
  end if;
  -- Escalado o prioridad alta → lo atiende un técnico (el agente no cierra tickets de alta)
  if v_escalar or p_prioridad = 'alta' then
    v_solucion := null;
  end if;

  if v_solucion is not null then
    perform set_config('mesa.autor', 'agente', true);
    perform set_config('mesa.nota', 'Resuelto con la base de conocimiento', true);
    update tickets t
       set categoria = p_categoria, prioridad = p_prioridad, escalado = false,
           id_solucion = v_solucion, resuelto_con_kb = true, estado = 'resuelto'
     where t.id = p_id;
    update base_conocimiento b set veces_usada = b.veces_usada + 1 where b.id = v_solucion;
  else
    update tickets t
       set categoria = p_categoria, prioridad = p_prioridad,
           escalado = v_escalar, motivo_escalamiento = v_motivo,
           id_tecnico = asignar_tecnico(p_categoria)
     where t.id = p_id;
  end if;

  return query
  select t.id, t.radicado, t.solicitante, t.correo_solicitante, t.asunto, t.descripcion,
         t.categoria, t.prioridad, t.estado, t.escalado, t.motivo_escalamiento,
         t.resuelto_con_kb, horas_atencion(t.prioridad),
         to_char(t.fecha_limite at time zone 'America/Bogota', 'DD/MM/YYYY HH24:MI'),
         tc.nombre, tc.correo, b.titulo, b.pasos
  from tickets t
  left join tecnicos tc on tc.id = t.id_tecnico
  left join base_conocimiento b on b.id = t.id_solucion
  where t.id = p_id;
end $$;

-- 3.5 Cambiar el estado de un ticket (la usa el servidor MCP)
--     Regla del caso: el agente no puede cerrar un ticket de prioridad alta.
create function actualizar_estado(
  p_radicado text, p_estado text, p_nota text default null, p_autor text default 'tecnico'
) returns table (radicado text, estado_anterior text, estado_nuevo text, prioridad text)
language plpgsql as $$
declare
  v_ticket tickets%rowtype;
begin
  select * into v_ticket from tickets t where t.radicado = upper(trim(p_radicado));
  if not found then
    raise exception 'No existe el ticket %', p_radicado;
  end if;
  if p_autor in ('agente','claude') and p_estado = 'cerrado' and v_ticket.prioridad = 'alta' then
    raise exception 'Regla del caso: un ticket de prioridad alta solo lo cierra un técnico';
  end if;

  perform set_config('mesa.autor', coalesce(p_autor, 'tecnico'), true);
  perform set_config('mesa.nota', coalesce(p_nota, ''), true);
  update tickets t set estado = p_estado where t.id = v_ticket.id;

  return query select v_ticket.radicado, v_ticket.estado, p_estado, v_ticket.prioridad;
end $$;

-- ---------------------------------------------------------------------
-- 4. Vistas de consulta
-- ---------------------------------------------------------------------

-- Tickets con nombres legibles (para el MCP y los reportes)
create view v_tickets_detalle as
select t.id, t.radicado, t.fecha_creacion, t.solicitante, t.correo_solicitante, t.area,
       t.asunto, t.descripcion, t.canal, t.categoria, t.prioridad, t.estado, t.escalado,
       t.motivo_escalamiento, t.resuelto_con_kb, t.fecha_limite,
       t.fecha_primera_respuesta, t.fecha_resolucion,
       tc.nombre as tecnico_nombre, tc.correo as tecnico_correo,
       case
         when t.fecha_limite is null then null
         when t.estado in ('resuelto','cerrado') then
              case when t.fecha_resolucion <= t.fecha_limite then 'cumplido' else 'incumplido' end
         when now() > t.fecha_limite then 'vencido'
         else 'en tiempo'
       end as estado_tiempo
from tickets t
left join tecnicos tc on tc.id = t.id_tecnico;

-- Tickets abiertos por vencer (o ya vencidos).
-- Umbral: alta 1 h antes, media 4 h antes, baja 12 h antes.
create view v_tickets_por_vencer as
select t.id, t.radicado, t.solicitante, t.descripcion, t.categoria, t.prioridad, t.estado,
       t.escalado, t.fecha_creacion, t.fecha_limite,
       to_char(t.fecha_limite at time zone 'America/Bogota', 'DD/MM/YYYY HH24:MI') as fecha_limite_texto,
       round(extract(epoch from (t.fecha_limite - now())) / 60)::integer as minutos_restantes,
       (now() > t.fecha_limite) as vencido,
       tc.nombre as tecnico_nombre, tc.correo as tecnico_correo,
       t.alerta_enviada_en
from tickets t
left join tecnicos tc on tc.id = t.id_tecnico
where t.estado in ('abierto','en_curso','en_espera')
  and t.fecha_limite is not null
  and t.fecha_limite - now() <= case t.prioridad when 'alta' then interval '1 hour'
                                                when 'media' then interval '4 hours'
                                                else interval '12 hours' end
order by t.fecha_limite;

-- ---------------------------------------------------------------------
-- 5. Indicadores (los 4 mínimos del caso)
-- ---------------------------------------------------------------------

-- 5.1 Tiempo promedio de primera respuesta (horas), general y por prioridad
create view v_ind_primera_respuesta as
select coalesce(prioridad, 'TOTAL') as prioridad,
       count(*) as tickets,
       round(avg(extract(epoch from (fecha_primera_respuesta - fecha_creacion)) / 3600)::numeric, 2)
         as horas_promedio
from tickets
where fecha_primera_respuesta is not null
group by rollup (prioridad);

-- 5.2 Porcentaje de tickets atendidos a tiempo (resueltos/cerrados antes de la fecha límite)
create view v_ind_cumplimiento as
select coalesce(prioridad, 'TOTAL') as prioridad,
       count(*) as tickets_resueltos,
       count(*) filter (where fecha_resolucion <= fecha_limite) as a_tiempo,
       round(100.0 * count(*) filter (where fecha_resolucion <= fecha_limite) / count(*), 1)
         as porcentaje_a_tiempo
from tickets
where estado in ('resuelto','cerrado') and fecha_limite is not null
group by rollup (prioridad);

-- 5.3 Tickets por categoría
create view v_ind_por_categoria as
select coalesce(categoria, 'sin clasificar') as categoria, count(*) as tickets,
       round(100.0 * count(*) / sum(count(*)) over (), 1) as porcentaje
from tickets
group by categoria
order by tickets desc;

-- 5.4 Porcentaje resuelto con la base de conocimiento
create view v_ind_base_conocimiento as
select count(*) filter (where resuelto_con_kb) as resueltos_con_kb,
       count(*) as tickets_clasificados,
       round(100.0 * count(*) filter (where resuelto_con_kb) / nullif(count(*), 0), 1)
         as porcentaje_kb
from tickets
where categoria is not null;

-- Resumen en una sola fila (para el reporte y para resumen_tiempos del MCP)
create view v_indicadores as
select
  (select horas_promedio      from v_ind_primera_respuesta where prioridad = 'TOTAL') as horas_primera_respuesta,
  (select porcentaje_a_tiempo from v_ind_cumplimiento      where prioridad = 'TOTAL') as porcentaje_a_tiempo,
  (select porcentaje_kb       from v_ind_base_conocimiento)                          as porcentaje_resuelto_kb,
  (select count(*) from tickets where estado in ('abierto','en_curso','en_espera'))   as tickets_abiertos,
  (select count(*) from v_tickets_por_vencer where vencido)                          as tickets_vencidos;
