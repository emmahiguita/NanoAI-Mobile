# Auditoria visual y correcciones - 2026-11-03

## Alcance
Capturas de Conexiones y herramientas, Metodos de Pago y Sesiones de IA Web.
Revision de codigo y cambios locales, sin pruebas ni acciones en dispositivo.

## Hallazgos y cambios
- Busqueda MCP: marco del contenedor mas borde de foco heredado. Se reemplaza por NanoSearchField compartido con Mensajes, sin contorno de acento.
- Mensajes: menu de categorias y chips modificaban el mismo estado. Se conserva la fila de chips, incluidos Contactos y contadores; se retira el menu redundante.
- Pagos: borde de acento en tarjeta activa y foco heredado. Se usa contorno neutro; indicador y pista del interruptor tienen colores explicitos compartidos.
- Teclado: NanoDockViewport consumia insets sin reducir siempre el espacio de contenido. Ahora descuenta fisicamente el teclado una vez para contenido no fullBleed.
- Asistente Flutter: se oculta temporalmente ante modales registrados y, si esta compacto, ante el teclado. Offstage conserva editor, estado y sesion; TickerMode pausa animaciones descendientes.
- Hub MCP: pestanas desplazables con etiquetas completas y seleccion sin borde de acento.
- Sesiones Web: se elimina el signo mas duplicado; el titulo dispone de espacio flexible y el boton usa borde neutro.

## Archivos fuente afectados
- lib/core/widgets/nano_search_field.dart (nuevo).
- lib/core/widgets/navigation/nano_dock_viewport.dart.
- lib/features/automation/presentation/screens/mcp_skills_hub_screen.dart.
- lib/features/automation/presentation/screens/mcp_hub_store_filters.dart.
- lib/features/automation/presentation/screens/mcp_hub_chrome.dart.
- lib/features/automation/presentation/messaging_center/messaging_search_bar.dart.
- lib/features/automation/presentation/widgets/dialogs/payment_method_card.dart.
- lib/features/automation/presentation/widgets/dialogs/payment_methods_guided_view.dart.
- lib/features/browser_ai/presentation/sheets/ai_web_sessions_sheet.dart.
- lib/features/chat/nano_everywhere/nano_floating_assistant.dart.
- lib/features/chat/nano_everywhere/nano_floating_assistant_view.dart.

## Comprobaciones
- Formato aplicado exclusivamente a los archivos afectados.
- Analisis estatico dirigido: No issues found.
- git diff --check dirigido: sin errores.
- Los 11 archivos fuente afectados tienen menos de 200 lineas; maximo 196.
- Se conservaron los cambios previos del repositorio.

## Limites y pendientes
No se compilo, instalo ni observo el resultado en dispositivo.
La correccion del asistente afecta la superficie Flutter. El servicio Android ya contiene una politica independiente para ocultarse al estar Nano en primer plano; no se verifico su ejecucion.
No se certifica ausencia de solapamientos en toda la app. Revisar visualmente teclado, modales, texto ampliado y orientacion horizontal cuando se autorice.
Biblioteca y Modelos mantienen sus buscadores actuales: la unificacion de esta entrega abarca MCP y Mensajes.
El ultimo elemento parcialmente visible en una lista desplazable no demuestra por si solo un defecto de recorte.
