# Control masivo de IA y legibilidad de Contactos

## Comportamiento implementado
Gestionar IA de varios contactos permite seleccionar uno, varios o todos los contactos visibles y pulsar Desactivar IA o Activar IA.
La operacion usa ConversationOwnershipStore: human pausa la IA, bot la habilita expresamente.
El mismo helper conserva los alias utilizados por el control individual (JID, numero y nombre).
No cambia el agente asignado, la regla global ni el modo de alcance all/selected.
Seleccionar todos afecta el filtro visible actual; no incluye contactos ocultos por la busqueda ni futuros contactos nuevos.
Las escrituras son secuenciales y se esperan. Se bloquean cambios simultaneos en esta lista, se retiran de la seleccion los contactos completados y se informa el numero confirmado si el lote falla.
No es una transaccion atomica de todo el lote: un fallo puede dejar una parte guardada. No se declara exito total sin confirmacion.
No envia mensajes, no abre WhatsApp y no cancela retroactivamente envios ya ejecutados.

## Diseno corregido
- Superficies del tema estables sobre el fondo: controles de seleccion, politica y tarjetas.
- Textos de politica mas grandes y sin afirmar que el agente esta ejecutandose por tener un filtro seleccionado.
- Acciones adaptables mediante Wrap; dropdown y boton separados para evitar compresion horizontal.
- Nombres de contacto y numeros pueden ocupar varias lineas.
- Pausa individual comparte persistencia con el lote y muestra errores de guardado.
- Se corrige la identidad de apertura phone:digits para contactos sin JID y el texto incompleto de agenda.

## Limites
No se ejecutaron pruebas, compilacion, instalacion ni acciones sobre contactos del dispositivo.
Los cambios estan en codigo; la version instalada no se ha actualizado.
El contrato de alias es el existente: esta tarea no cambia la resolucion global de contactos con nombres repetidos.

## Archivos y lineas
- lib/features/automation/presentation/messaging_center/messaging_contact_selection_list.dart: 122
- lib/features/automation/presentation/messaging_center/messaging_contact_selection_actions.part.dart: 85
- lib/features/automation/presentation/messaging_center/messaging_contact_selection_controls.part.dart: 141
- lib/features/automation/presentation/messaging_center/messaging_contact_ownership_actions.dart: 20
- lib/features/automation/presentation/messaging_center/messaging_contacts_policy_bar.dart: 74
- lib/features/automation/presentation/messaging_center/whatsapp_contact_card.dart: 147
- lib/features/automation/presentation/messaging_center/whatsapp_contact_state_button.part.dart: 82

## Verificacion
Analisis estatico dirigido: No issues found.
git diff --check dirigido sin errores.
Siete archivos afectados, todos menores de 200 lineas.
Actualizacion del grafo pendiente: no produjo resultado y se interrumpio.
