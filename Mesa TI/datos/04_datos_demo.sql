-- =====================================================================
--  04_datos_demo.sql — correr JUSTO ANTES de la sustentación
--
--  Los 35 tickets de prueba son de noviembre, así que para la fecha de la
--  demo los abiertos ya estarán vencidos. Este script crea 4 tickets
--  "frescos", calculados desde la hora actual, para que la pregunta
--  «¿qué tickets de alta prioridad están por vencer?» tenga respuesta.
--  Se puede correr varias veces: primero borra los de la demo anterior.
-- =====================================================================

delete from tickets where asunto = '[demo]';

insert into tickets (fecha_creacion, solicitante, correo_solicitante, area, asunto, descripcion,
                     canal, categoria, prioridad, estado, id_tecnico)
values
  (now() - interval '3 hours 15 minutes', 'Gloria Henao', 'gloria.henao@logisticapacifico.test',
   'Tesorería', '[demo]', 'El computador de tesorería no enciende y hoy hay pago a proveedores',
   'correo', 'hardware', 'alta', 'abierto', 1),
  (now() - interval '3 hours 40 minutes', 'Esteban Rueda', 'esteban.rueda@logisticapacifico.test',
   'Despachos', '[demo]', 'Se cayó la red del área de despachos, ningún equipo tiene internet',
   'correo', 'red', 'alta', 'en_curso', 3),
  (now() - interval '21 hours', 'Juliana Arias', 'juliana.arias@logisticapacifico.test',
   'Ventas', '[demo]', 'El CRM muestra un error al guardar las cotizaciones',
   'correo', 'software', 'media', 'abierto', 2),
  (now() - interval '65 hours', 'Tomás Giraldo', 'tomas.giraldo@logisticapacifico.test',
   'Compras', '[demo]', 'Solicito una diadema para las llamadas con proveedores',
   'correo', 'otro', 'baja', 'abierto', 3);

-- Ver qué quedó por vencer
select radicado, prioridad, estado, minutos_restantes, tecnico_nombre
from v_tickets_por_vencer
where not vencido;
