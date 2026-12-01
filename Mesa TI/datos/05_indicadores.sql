-- =====================================================================
--  05_indicadores.sql — consultas de los 4 indicadores mínimos del caso
--  (las vistas se crean en 01_esquema.sql; aquí solo se consultan)
-- =====================================================================

-- Resumen en una fila
select * from v_indicadores;

-- 1. Tiempo promedio de primera respuesta (horas), general y por prioridad
select * from v_ind_primera_respuesta;

-- 2. Porcentaje de tickets atendidos a tiempo
--    "A tiempo" = resuelto o cerrado antes de su fecha límite
--    (alta 4 h, media 24 h, baja 72 h desde la creación)
select * from v_ind_cumplimiento;

-- 3. Tickets por categoría
select * from v_ind_por_categoria;

-- 4. Porcentaje resuelto con la base de conocimiento
select * from v_ind_base_conocimiento;

-- Extra: soluciones de la base de conocimiento más usadas
select titulo, categoria, veces_usada
from base_conocimiento
order by veces_usada desc, id;
