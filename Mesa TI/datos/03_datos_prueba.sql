-- =====================================================================
--  03_datos_prueba.sql — datos FICTICIOS (Ley 1581 de 2012: nada real)
--  3 técnicos · 13 soluciones · 35 tickets
--  Ejecutar después de 01_esquema.sql, en una base recién creada.
--  Los correos de los técnicos son alias de la mesa (proyectofinalsda+tecnicoN):
--  llegan a la misma bandeja. Si quieren, cámbienlos por los del equipo (al final).
-- =====================================================================

insert into tecnicos (nombre, correo, especialidades) values
  ('Andrés Cárdenas', 'proyectofinalsda+tecnico1@gmail.com', array['hardware', 'red']),
  ('Natalia Ríos', 'proyectofinalsda+tecnico2@gmail.com', array['software', 'accesos']),
  ('Felipe Arango', 'proyectofinalsda+tecnico3@gmail.com', array['red', 'hardware', 'otro']);

insert into base_conocimiento (categoria, titulo, palabras_clave, pasos) values
  ('hardware', 'El computador no enciende', 'prende,enciende,arranca,pantalla negra', '1. Revisa que el cable de poder esté bien conectado al equipo y a la toma.
2. Si es portátil, conecta el cargador y espera 5 minutos.
3. Mantén presionado el botón de encendido 15 segundos y vuelve a intentarlo.
4. Si sigue sin encender, responde este correo y un técnico irá a tu puesto.'),
  ('hardware', 'La impresora no imprime', 'impresora,imprime,atasco,cola de impresion', '1. Verifica que la impresora esté encendida y sin luces de error.
2. Abre la bandeja y retira cualquier hoja atascada.
3. En tu computador ve a Configuración > Impresoras, abre la cola y cancela los documentos pendientes.
4. Vuelve a enviar la impresión.'),
  ('hardware', 'El mouse o el teclado no responden', 'mouse,raton,teclado', '1. Desconecta el mouse o teclado y conéctalo en otro puerto USB.
2. Si es inalámbrico, cambia las pilas y revisa que el receptor USB esté conectado.
3. Reinicia el computador.'),
  ('hardware', 'El monitor no muestra imagen', 'monitor,sin senal,segunda pantalla,imagen', '1. Revisa que el monitor esté encendido (luz del botón).
2. Ajusta el cable de video (HDMI o DisplayPort) en ambos extremos.
3. Presiona Windows + P y elige «Extender» o «Duplicar».'),
  ('software', 'Un programa no abre o se cierra solo', 'no abre,se cierra,se congela,se cuelga,no responde', '1. Cierra el programa por completo (Ctrl + Shift + Esc > Finalizar tarea).
2. Reinicia el computador.
3. Ábrelo de nuevo. Si vuelve a fallar, responde este correo con una captura del error.'),
  ('software', 'Instalar un programa autorizado (Zoom, Teams, Acrobat)', 'instalar,zoom,teams,acrobat,descargar programa', '1. Abre el «Portal de Software» desde el menú Inicio.
2. Busca el programa (Zoom, Teams, Acrobat Reader).
3. Haz clic en «Instalar» y espera a que termine.
Si el programa no aparece en el portal, responde este correo para que un técnico lo revise.'),
  ('software', 'Outlook no recibe ni envía correos', 'outlook,llegan los correos,sincroniza,bandeja', '1. Revisa en la parte inferior de Outlook que diga «Conectado».
2. Ve a Enviar y recibir > Enviar y recibir todas las carpetas.
3. Cierra Outlook y ábrelo de nuevo.
4. Si el problema sigue, entra al correo desde el navegador para confirmar que la cuenta funciona.'),
  ('software', 'Recuperar un archivo de Excel o Word', 'recuperar,danado,no guarde,se borro,excel,word', '1. Abre Excel o Word y ve a Archivo > Información > Administrar documento > Recuperar documentos no guardados.
2. Si el archivo estaba en OneDrive, clic derecho > Historial de versiones.
3. Guarda la copia recuperada con otro nombre.'),
  ('red', 'No hay internet en el puesto', 'internet,cable de red,no carga', '1. Revisa que el cable de red esté conectado al computador y a la toma de la pared.
2. Desactiva y activa la red: Configuración > Red > Cambiar opciones del adaptador.
3. Reinicia el computador.
4. Pregunta a un compañero cercano si él sí tiene internet y cuéntanos en la respuesta.'),
  ('red', 'Conectarse al Wi-Fi de la empresa', 'wifi,wi-fi,red inalambrica,invitados', '1. Selecciona la red «LP-Corporativa» (empleados) o «LP-Invitados» (visitantes).
2. Ingresa con tu usuario de red.
3. Para invitados, la clave se pide en recepción; nunca la enviamos por correo.'),
  ('red', 'La VPN no conecta', 'vpn,conexion remota,desde la casa,desde casa', '1. Confirma que tienes internet en casa abriendo cualquier página.
2. Cierra la VPN por completo y ábrela de nuevo.
3. Revisa que la fecha y hora del computador sean correctas.
4. Si sigue sin conectar, responde con una captura del mensaje de error.'),
  ('otro', 'Solicitar un equipo o periférico nuevo', 'solicito,solicitar,nuevo computador,diadema,audifonos,silla', '1. Pide la aprobación de tu jefe inmediato por correo.
2. Reenvía esa aprobación a la mesa de ayuda indicando el elemento y tu área.
3. Un técnico te confirmará la fecha de entrega.'),
  ('accesos', 'Acceso a una carpeta compartida', 'carpeta,permiso,unidad de red', '1. Pide a tu jefe que apruebe el acceso por correo indicando el nombre de la carpeta.
2. Reenvía la aprobación a la mesa de ayuda.
3. Cuando te confirmemos, cierra sesión y vuelve a entrar para ver la carpeta.');

insert into tickets (fecha_creacion, solicitante, correo_solicitante, area, descripcion, canal,
                     categoria, prioridad, estado, escalado, motivo_escalamiento, id_tecnico,
                     id_solucion, resuelto_con_kb, fecha_primera_respuesta, fecha_resolucion) values
  ('2026-11-03 08:15:00-05', 'Laura Gómez', 'laura.gomez@logisticapacifico.test', 'Contabilidad', 'No abre el programa contable', 'correo', 'software', 'alta', 'cerrado', false, null, 2, null, false, '2026-11-03 08:45:00-05', '2026-11-03 11:15:00-05'),
  ('2026-11-03 09:40:00-05', 'Pedro Ruiz', 'pedro.ruiz@logisticapacifico.test', 'Bodega', 'La impresora de etiquetas no imprime', 'correo', 'hardware', 'media', 'cerrado', false, null, 1, null, false, '2026-11-03 11:40:00-05', '2026-11-04 05:40:00-05'),
  ('2026-11-04 10:05:00-05', 'Ana Torres', 'ana.torres@logisticapacifico.test', 'Ventas', 'Olvidé mi contraseña del correo', 'correo', 'accesos', 'media', 'en_curso', true, 'Regla de seguridad: los cambios de contraseña siempre los atiende un técnico', 2, null, false, '2026-11-04 11:05:00-05', null),
  ('2026-11-04 14:30:00-05', 'Jorge Mejía', 'jorge.mejia@logisticapacifico.test', 'Gerencia', 'No hay internet en la sala de juntas', 'correo', 'red', 'alta', 'abierto', false, null, 1, null, false, null, null),
  ('2026-11-05 07:55:00-05', 'Diana Rojas', 'diana.rojas@logisticapacifico.test', 'Talento humano', 'Necesito instalar Zoom', 'correo', 'software', 'baja', 'abierto', false, null, 2, null, false, null, null),
  ('2026-11-05 11:20:00-05', 'Camilo Vargas', 'camilo.vargas@logisticapacifico.test', 'Despachos', 'El mouse no responde, ya cambié de puerto y nada', 'correo', 'hardware', 'baja', 'resuelto', false, null, null, 3, true, '2026-11-05 11:21:12-05', '2026-11-05 11:21:12-05'),
  ('2026-11-06 08:05:00-05', 'Sofía Herrera', 'sofia.herrera@logisticapacifico.test', 'Facturación', 'No puedo facturar, el sistema de facturación se cierra solo y hay camiones esperando', 'correo', 'software', 'alta', 'cerrado', false, null, 2, null, false, '2026-11-06 08:23:00-05', '2026-11-06 10:35:00-05'),
  ('2026-11-06 15:45:00-05', 'Mauricio Peña', 'mauricio.pena@logisticapacifico.test', 'Bodega', 'El lector de código de barras no lee las etiquetas', 'correo', 'hardware', 'media', 'cerrado', false, null, 3, null, false, '2026-11-06 18:45:00-05', '2026-11-07 21:45:00-05'),
  ('2026-11-09 07:30:00-05', 'Ana Torres', 'ana.torres@logisticapacifico.test', 'Ventas', 'Me bloquearon el usuario del CRM por intentos fallidos de clave', 'correo', 'accesos', 'alta', 'cerrado', true, 'Regla de seguridad: los cambios de contraseña siempre los atiende un técnico', 2, null, false, '2026-11-09 07:54:00-05', '2026-11-09 09:00:00-05'),
  ('2026-11-09 09:10:00-05', 'Ricardo León', 'ricardo.leon@logisticapacifico.test', 'Compras', 'Outlook no sincroniza, no me llegan los correos desde ayer', 'correo', 'software', 'media', 'resuelto', false, null, null, 7, true, '2026-11-09 09:11:12-05', '2026-11-09 09:11:12-05'),
  ('2026-11-09 13:00:00-05', 'Paola Quintero', 'paola.quintero@logisticapacifico.test', 'Contabilidad', 'Necesito acceso a la carpeta compartida de cierres contables', 'correo', 'accesos', 'baja', 'cerrado', false, null, 2, null, false, '2026-11-09 19:00:00-05', '2026-11-11 05:00:00-05'),
  ('2026-11-10 08:20:00-05', 'Jorge Mejía', 'jorge.mejia@logisticapacifico.test', 'Gerencia', 'La VPN no conecta desde la casa y tengo junta con un cliente', 'correo', 'red', 'alta', 'cerrado', false, null, 1, null, false, '2026-11-10 09:50:00-05', '2026-11-10 14:20:00-05'),
  ('2026-11-10 10:35:00-05', 'Luisa Cifuentes', 'luisa.cifuentes@logisticapacifico.test', 'Talento humano', 'La segunda pantalla del monitor no da imagen', 'correo', 'hardware', 'baja', 'resuelto', false, null, null, 4, true, '2026-11-10 10:36:12-05', '2026-11-10 10:36:12-05'),
  ('2026-11-11 09:00:00-05', 'Hernán Salcedo', 'hernan.salcedo@logisticapacifico.test', 'Despachos', 'La impresora del muelle 2 no imprime las guías', 'correo', 'hardware', 'media', 'cerrado', false, null, 1, null, false, '2026-11-11 10:00:00-05', '2026-11-11 18:00:00-05'),
  ('2026-11-11 16:10:00-05', 'Valeria Muñoz', 'valeria.munoz@logisticapacifico.test', 'Ventas', 'Se me borró un archivo de Excel con la proyección de ventas, no guardé', 'correo', 'software', 'media', 'resuelto', false, null, null, 8, true, '2026-11-11 16:11:12-05', '2026-11-11 16:11:12-05'),
  ('2026-11-12 07:45:00-05', 'Óscar Bedoya', 'oscar.bedoya@logisticapacifico.test', 'Bodega', 'No hay internet en toda la bodega, no podemos registrar despachos', 'correo', 'red', 'alta', 'cerrado', false, null, 3, null, false, '2026-11-12 07:57:00-05', '2026-11-12 13:15:00-05'),
  ('2026-11-12 11:30:00-05', 'Carolina Patiño', 'carolina.patino@logisticapacifico.test', 'Mercadeo', 'Necesito instalar Canva en mi portátil', 'correo', 'software', 'baja', 'cerrado', false, null, 2, null, false, '2026-11-12 21:30:00-05', '2026-11-14 13:30:00-05'),
  ('2026-11-13 08:50:00-05', 'Laura Gómez', 'laura.gomez@logisticapacifico.test', 'Contabilidad', 'Cambio de contraseña del sistema contable, me pide actualizarla', 'correo', 'accesos', 'media', 'cerrado', true, 'Regla de seguridad: los cambios de contraseña siempre los atiende un técnico', 2, null, false, '2026-11-13 10:50:00-05', '2026-11-13 12:50:00-05'),
  ('2026-11-13 14:15:00-05', 'Andrea Ocampo', 'andrea.ocampo@logisticapacifico.test', 'Servicio al cliente', 'La diadema no se escucha en las llamadas', 'correo', 'hardware', 'media', 'cerrado', false, null, 3, null, false, '2026-11-13 18:15:00-05', '2026-11-14 16:15:00-05'),
  ('2026-11-16 08:05:00-05', 'Ricardo León', 'ricardo.leon@logisticapacifico.test', 'Compras', 'Solicito un computador nuevo para el practicante que llega el lunes', 'correo', 'otro', 'baja', 'cerrado', false, null, 3, null, false, '2026-11-17 04:05:00-05', '2026-11-19 06:05:00-05'),
  ('2026-11-16 10:40:00-05', 'Natalia Gil', 'natalia.gil@logisticapacifico.test', 'Facturación', 'El Wi-Fi de invitados no deja conectar al auditor externo', 'correo', 'red', 'media', 'resuelto', false, null, null, 10, true, '2026-11-16 10:41:12-05', '2026-11-16 10:41:12-05'),
  ('2026-11-17 07:20:00-05', 'Sofía Herrera', 'sofia.herrera@logisticapacifico.test', 'Facturación', 'El computador no prende y tengo que cerrar la facturación del día', 'correo', 'hardware', 'alta', 'cerrado', false, null, 1, null, false, '2026-11-17 07:50:00-05', '2026-11-17 12:20:00-05'),
  ('2026-11-17 13:30:00-05', 'Felipe Ortiz', 'felipe.ortiz@logisticapacifico.test', 'Despachos', 'El programa de rutas se congela al exportar', 'correo', 'software', 'media', 'cerrado', false, null, 2, null, false, '2026-11-17 16:00:00-05', '2026-11-18 11:30:00-05'),
  ('2026-11-18 09:25:00-05', 'Mónica Zuluaga', 'monica.zuluaga@logisticapacifico.test', 'Gerencia', 'Quiero saber si me pueden prestar un video beam para el viernes', 'correo', 'otro', 'baja', 'cerrado', false, null, 3, null, false, '2026-11-18 17:25:00-05', '2026-11-19 15:25:00-05'),
  ('2026-11-19 08:00:00-05', 'Camilo Vargas', 'camilo.vargas@logisticapacifico.test', 'Despachos', 'La impresora no imprime, sale la hoja en blanco', 'correo', 'hardware', 'media', 'resuelto', false, null, null, 2, true, '2026-11-19 08:01:12-05', '2026-11-19 08:01:12-05'),
  ('2026-11-19 15:50:00-05', 'Paola Quintero', 'paola.quintero@logisticapacifico.test', 'Contabilidad', 'Necesito permiso para entrar a la unidad de red de tesorería', 'correo', 'accesos', 'media', 'cerrado', false, null, 2, null, false, '2026-11-19 20:50:00-05', '2026-11-20 19:50:00-05'),
  ('2026-11-20 10:10:00-05', 'Hernán Salcedo', 'hernan.salcedo@logisticapacifico.test', 'Despachos', 'No tengo internet en el puesto, el cable de red parece suelto', 'correo', 'red', 'media', 'resuelto', false, null, null, 9, true, '2026-11-20 10:11:12-05', '2026-11-20 10:11:12-05'),
  ('2026-11-23 08:35:00-05', 'Valeria Muñoz', 'valeria.munoz@logisticapacifico.test', 'Ventas', 'El CRM está muy lento y no carga los clientes', 'correo', 'software', 'media', 'cerrado', false, null, 2, null, false, '2026-11-23 11:35:00-05', '2026-11-24 02:35:00-05'),
  ('2026-11-23 11:00:00-05', 'Óscar Bedoya', 'oscar.bedoya@logisticapacifico.test', 'Bodega', 'Olvidé la clave del computador de la bodega', 'correo', 'accesos', 'alta', 'cerrado', true, 'Regla de seguridad: los cambios de contraseña siempre los atiende un técnico', 2, null, false, '2026-11-23 11:18:00-05', '2026-11-23 13:00:00-05'),
  ('2026-11-24 09:15:00-05', 'Andrea Ocampo', 'andrea.ocampo@logisticapacifico.test', 'Servicio al cliente', 'Necesito instalar Teams para las reuniones', 'correo', 'software', 'baja', 'resuelto', false, null, null, 6, true, '2026-11-24 09:16:12-05', '2026-11-24 09:16:12-05'),
  ('2026-11-24 14:40:00-05', 'Mauricio Peña', 'mauricio.pena@logisticapacifico.test', 'Bodega', 'El teclado de la estación de despachos tiene teclas que no funcionan', 'correo', 'hardware', 'baja', 'en_espera', false, null, 1, null, false, '2026-11-24 20:40:00-05', null),
  ('2026-11-25 08:10:00-05', 'Luisa Cifuentes', 'luisa.cifuentes@logisticapacifico.test', 'Talento humano', 'El portal de nómina muestra error al generar los desprendibles', 'correo', 'software', 'alta', 'cerrado', false, null, 2, null, false, '2026-11-25 09:10:00-05', '2026-11-25 14:40:00-05'),
  ('2026-11-26 10:00:00-05', 'Mónica Zuluaga', 'monica.zuluaga@logisticapacifico.test', 'Gerencia', 'La señal del Wi-Fi en la oficina de gerencia es muy débil', 'correo', 'red', 'media', 'en_curso', false, null, 3, null, false, '2026-11-26 14:00:00-05', null),
  ('2026-11-27 13:20:00-05', 'Felipe Ortiz', 'felipe.ortiz@logisticapacifico.test', 'Despachos', 'Solicito una diadema nueva, la actual tiene el cable roto', 'correo', 'otro', 'baja', 'abierto', false, null, 3, null, false, null, null),
  ('2026-11-28 09:05:00-05', 'Natalia Gil', 'natalia.gil@logisticapacifico.test', 'Facturación', 'Me sale un error de certificado al entrar al portal de la DIAN', 'correo', 'software', 'media', 'en_curso', false, null, 2, null, false, '2026-11-28 11:05:00-05', null);

-- Historial de cambios de estado (la creación ya la registra el trigger)
insert into historial_ticket (id_ticket, fecha, estado_anterior, estado_nuevo, nota, autor) values
  ((select id from tickets where radicado = 'TI-0001'), '2026-11-03 08:45:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0001'), '2026-11-03 11:15:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0002'), '2026-11-03 11:40:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0002'), '2026-11-04 05:40:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0003'), '2026-11-04 11:05:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0006'), '2026-11-05 11:21:12-05', 'abierto', 'resuelto', 'Resuelto con la base de conocimiento', 'agente'),
  ((select id from tickets where radicado = 'TI-0007'), '2026-11-06 08:23:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0007'), '2026-11-06 10:35:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0008'), '2026-11-06 18:45:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0008'), '2026-11-07 21:45:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0009'), '2026-11-09 07:54:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0009'), '2026-11-09 09:00:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0010'), '2026-11-09 09:11:12-05', 'abierto', 'resuelto', 'Resuelto con la base de conocimiento', 'agente'),
  ((select id from tickets where radicado = 'TI-0011'), '2026-11-09 19:00:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0011'), '2026-11-11 05:00:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0012'), '2026-11-10 09:50:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0012'), '2026-11-10 14:20:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0013'), '2026-11-10 10:36:12-05', 'abierto', 'resuelto', 'Resuelto con la base de conocimiento', 'agente'),
  ((select id from tickets where radicado = 'TI-0014'), '2026-11-11 10:00:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0014'), '2026-11-11 18:00:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0015'), '2026-11-11 16:11:12-05', 'abierto', 'resuelto', 'Resuelto con la base de conocimiento', 'agente'),
  ((select id from tickets where radicado = 'TI-0016'), '2026-11-12 07:57:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0016'), '2026-11-12 13:15:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0017'), '2026-11-12 21:30:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0017'), '2026-11-14 13:30:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0018'), '2026-11-13 10:50:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0018'), '2026-11-13 12:50:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0019'), '2026-11-13 18:15:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0019'), '2026-11-14 16:15:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0020'), '2026-11-17 04:05:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0020'), '2026-11-19 06:05:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0021'), '2026-11-16 10:41:12-05', 'abierto', 'resuelto', 'Resuelto con la base de conocimiento', 'agente'),
  ((select id from tickets where radicado = 'TI-0022'), '2026-11-17 07:50:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0022'), '2026-11-17 12:20:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0023'), '2026-11-17 16:00:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0023'), '2026-11-18 11:30:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0024'), '2026-11-18 17:25:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0024'), '2026-11-19 15:25:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0025'), '2026-11-19 08:01:12-05', 'abierto', 'resuelto', 'Resuelto con la base de conocimiento', 'agente'),
  ((select id from tickets where radicado = 'TI-0026'), '2026-11-19 20:50:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0026'), '2026-11-20 19:50:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0027'), '2026-11-20 10:11:12-05', 'abierto', 'resuelto', 'Resuelto con la base de conocimiento', 'agente'),
  ((select id from tickets where radicado = 'TI-0028'), '2026-11-23 11:35:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0028'), '2026-11-24 02:35:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0029'), '2026-11-23 11:18:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0029'), '2026-11-23 13:00:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0030'), '2026-11-24 09:16:12-05', 'abierto', 'resuelto', 'Resuelto con la base de conocimiento', 'agente'),
  ((select id from tickets where radicado = 'TI-0031'), '2026-11-24 20:40:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0031'), '2026-11-24 22:40:00-05', 'en_curso', 'en_espera', 'Esperando repuesto', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0032'), '2026-11-25 09:10:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0032'), '2026-11-25 14:40:00-05', 'en_curso', 'cerrado', 'Solucionado', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0033'), '2026-11-26 14:00:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico'),
  ((select id from tickets where radicado = 'TI-0035'), '2026-11-28 11:05:00-05', 'abierto', 'en_curso', 'Técnico revisando', 'tecnico');

-- Cuántas veces se ha usado cada solución
update base_conocimiento b set veces_usada = (select count(*) from tickets t where t.id_solucion = b.id);

-- Los tickets abiertos de noviembre ya tuvieron su alerta (evita 7 correos de golpe al activar el flujo de alertas)
update tickets set alerta_enviada_en = fecha_limite - interval '1 hour' where estado in ('abierto','en_curso','en_espera');

-- ▼ Cambien estos correos por los del equipo para recibir las notificaciones en la demo
-- update tecnicos set correo = 'correo.de.sebas@gmail.com'      where id = 1;
-- update tecnicos set correo = 'correo.companero2@gmail.com'    where id = 2;
-- update tecnicos set correo = 'correo.companero3@gmail.com'    where id = 3;
