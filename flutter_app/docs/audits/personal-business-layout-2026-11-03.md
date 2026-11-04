# Nano Personal y Negocios: auditoria y correccion

## Causas confirmadas
- NanoShellBarScope era un contenedor sin efecto: no consumia la reserva de la barra.
- Las pesta?as compensaban el dock con margenes fijos diferentes: 90, 100 y reservas particulares del catalogo.
- Las filas desplazaban el control debajo del subtitulo en anchos menores de 330, aumentando la altura y exponiendolo a la barra.
- La cabecera comercial combinaba indicador, capsula de estado y switch; el nombre quedaba truncado.
- Las pesta?as de Personal y Negocios usaban contenedores, alturas y tipografias diferentes.
- El selector Personal mostraba Borrador seleccionado aunque el modo guardado fuera disabled.
- El boton de sesiones Web mantenia un signo mas textual ademas del icono.

## Correcciones
- Scope compartido consume fisicamente la reserva heredada; usa geometria compacta y area segura como respaldo para rutas autonomas. Evita consumo duplicado en scopes anidados y no vuelve a descontar teclado.
- Las once pesta?as usan un margen de contenido de 16; la navegacion conserva su capa flotante independiente.
- SettingsRow se extrae como componente compartido con iconos de 36, separadores alineados, controles laterales acotados y sin chevron para filas sin accion.
- NanoAgentTabs comparte presentacion y mantiene orden y controladores originales.
- Encabezados con escala de titulo de 22; Negocios permite nombre completo y conserva una sola accion de estado. En horizontal mantiene accion compacta.
- Memorias y Contactos separan vista de estado sin mover persistencia ni cambiar callbacks.
- Disabled se representa sin seleccion falsa; no se modifica el modo guardado hasta una seleccion explicita.
- Se elimina el signo mas duplicado en sesiones Web.

## Revision de logica
Personal lee y modifica la regla de MessagingPackage.whatsapp (com.whatsapp).
Negocios lee y modifica MessagingPackage.whatsappBusiness (com.whatsapp.w4b).
RuleRegistry comparte el mecanismo seed/remove, pero ruleIdForPackage asigna identificadores distintos a esos paquetes.
Se conserva la asignacion explicita por chat desde Mensajeria para atender un chat personal con Negocios.
No se fusionan memorias, catalogo, ajustes de identidad ni reglas de los agentes.
Esta evidencia de codigo no demuestra entrega real de mensajes ni permisos concedidos.

## Validacion y limites
- Analisis estatico de Personal, Negocios y componentes afectados: sin incidencias tras ajustes.
- Formato y revision de referencias aplicados.
- Sin pruebas, compilacion, instalacion ni observacion nueva en dispositivo.
- No se certifica ausencia global de bugs visuales. Las capturas corresponden a una version instalada cuya equivalencia con estos archivos no se comprobo.
- El grafo no pudo actualizarse: el comando no produjo resultado durante el plazo de trabajo y se interrumpio.
- Catalogo y editor de frases se separaron por vista, acciones y campos para cumplir el limite sin comprimir codigo. Se corrigio tambien el bloque de error de carga sin alterar su comportamiento.

## Archivos afectados y lineas
- lib\core\widgets\navigation\nano_shell_bar_scope.dart: 57
- lib\features\automation\presentation\widgets\settings_tile_components.dart: 85
- lib\features\automation\presentation\widgets\settings_row.dart: 147
- lib\features\automation\presentation\widgets\nano_agent_tabs.dart: 29
- lib\features\automation\presentation\business\nano_business_screen.dart: 145
- lib\features\automation\presentation\business\nano_business_header.dart: 64
- lib\features\automation\presentation\business\nano_business_status_badge.dart: 42
- lib\features\automation\presentation\business\nano_business_info_tab.dart: 187
- lib\features\automation\presentation\business\nano_business_catalog_tab.dart: 162
- lib\features\automation\presentation\business\nano_business_channels_tab.dart: 107
- lib\features\automation\presentation\business\nano_business_payments_tab.dart: 75
- lib\features\automation\presentation\business\nano_business_service_tab.dart: 145
- lib\features\automation\presentation\personal\nano_personal_screen.dart: 88
- lib\features\automation\presentation\personal\nano_personal_header.dart: 52
- lib\features\automation\presentation\personal\nano_personal_channels_tab.dart: 179
- lib\features\automation\presentation\personal\nano_personal_contacts_tab.dart: 180
- lib\features\automation\presentation\personal\nano_personal_contacts_tab_view.part.dart: 77
- lib\features\automation\presentation\personal\nano_personal_memory_tab.dart: 104
- lib\features\automation\presentation\personal\nano_personal_memory_tab_view.part.dart: 114
- lib\features\automation\presentation\personal\nano_personal_identity_tab.dart: 167
- lib\features\automation\presentation\personal\nano_personal_phrases_tab.dart: 143
- lib\features\automation\presentation\personal\nano_personal_phrase_actions.part.dart: 99
- lib\features\automation\presentation\personal\nano_personal_phrase_dialog.dart: 154
- lib\features\automation\presentation\personal\nano_personal_timing_tab.dart: 18
- lib\features\browser_ai\presentation\sheets\ai_web_sessions_sheet.dart: 159
- lib\features\automation\presentation\business\nano_business_catalog_actions.part.dart: 54
- lib\features\automation\presentation\personal\nano_personal_phrase_dialog_view.part.dart: 169
- lib\features\automation\presentation\personal\nano_personal_phrase_dialog_fields.part.dart: 75
