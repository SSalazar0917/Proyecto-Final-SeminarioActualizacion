-- =====================================================================
--  consultas_bitacora.sql — revisar las decisiones del agente
--  Ejecutar en Supabase: SQL Editor → pegar la consulta → Run
-- =====================================================================

-- 1. Últimas decisiones del agente (lo que se muestra en la sustentación)
select b.fecha at time zone 'America/Bogota' as fecha,
       t.radicado, b.categoria, b.prioridad, b.escalado, b.confianza, b.modelo,
       b.motivo,
       t.estado, t.resuelto_con_kb
from bitacora_agente b
join tickets t on t.id = b.id_ticket
order by b.fecha desc
limit 20;

-- 2. Qué herramientas usó el agente en cada ticket
select t.radicado,
       h ->> 'herramienta' as herramienta,
       h -> 'entrada'      as entrada
from bitacora_agente b
join tickets t on t.id = b.id_ticket
cross join lateral jsonb_array_elements(coalesce(b.salida -> 'herramientas', '[]'::jsonb)) as h
order by b.fecha desc, t.radicado;

-- 3. Ajustes que hizo la capa de validación en código (correcciones al agente)
select t.radicado, a as ajuste
from bitacora_agente b
join tickets t on t.id = b.id_ticket
cross join lateral jsonb_array_elements_text(coalesce(b.salida -> 'ajustes', '[]'::jsonb)) as a
order by b.fecha desc;

-- 4. Comparar lo que dijo el agente con lo que quedó guardado en el ticket
--    (la base puede escalar o quitar la solución automática por sus reglas)
select t.radicado,
       b.salida -> 'respuesta_agente' ->> 'prioridad' as prioridad_agente,
       t.prioridad                                   as prioridad_final,
       (b.salida -> 'respuesta_agente' ->> 'escalar')::boolean as agente_escalo,
       t.escalado                                    as quedo_escalado,
       t.motivo_escalamiento
from bitacora_agente b
join tickets t on t.id = b.id_ticket
order by b.fecha desc
limit 20;

-- 5. Resumen: cuántas veces escaló y cuántas usó el respaldo
select count(*)                                          as decisiones,
       count(*) filter (where escalado)                  as escaladas,
       count(*) filter (where modelo like 'respaldo%')   as con_respaldo,
       round(avg(confianza), 2)                          as confianza_promedio
from bitacora_agente;
