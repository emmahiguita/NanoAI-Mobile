# Ajustes canonicos y conversion deliberada a drawer

## Auditoria
- Ajustes generales y Sistema y Herramientas repetian el mismo control settings.voiceEnabled.
- La pantalla antigua AutomationSettingsScreen repetia modo, modelo y voz; no tenia referencias en lib, test, integration_test ni tool fuera de su declaracion.
- Ajustes del drawer ya navegaba a /settings. El acceso Sistema desde Inicio creaba una segunda interfaz de configuracion.
- La conversion por arrastre fue retirada en una correccion anterior para estabilizar la barra; esta entrega la recupera conforme al nuevo pedido.

## Correccion
- SettingsScreen es el centro canonico para ambos accesos.
- NanoSystemScreen queda como adaptador de entrada con area segura y retorno; no contiene otra copia de formularios.
- Se elimina automation_settings_screen.dart, sin consumidores actuales.
- Voz permanece una sola vez en AiEngineSettingsCard.
- Modo de ejecucion y modelo de automatizacion se conservan con sus selectores y proveedores originales.
- MCP, Bot Studio y Consola de Desarrollo mantienen destinos reales desde Ajustes.
- Permisos generales y diagnostico de ejecucion en segundo plano permanecen: no son funciones equivalentes y no se eliminan por parecido visual.
- Se retira el badge repetido del modelo y la reserva inferior fija sobredimensionada.
- Cabecera unica compacta con regreso cuando existe una ruta anterior.
- Gesture policy compartida: desplazamiento horizontal minimo 72 y dominante frente al vertical (factor 1.5), sin teclado en el shell.
- Drawer conserva lado del gesto, acceso a Ajustes, cierre y restauracion del dock completo. No reaparece el activador encima del titulo.

## Evidencia
Analisis estatico dirigido: No issues found.
git diff --check dirigido: sin errores.
Ocho archivos fuente nuevos o modificados, todos bajo 200 lineas; una pantalla antigua eliminada.
No se ejecutaron pruebas ni recorridos de dispositivo.

## Archivos
- lib/features/settings/presentation/screens/settings_screen.dart
- lib/features/settings/presentation/widgets/settings_header_section.dart
- lib/features/settings/presentation/widgets/automation_runtime_settings_section.dart
- lib/features/settings/presentation/widgets/automation_tools_settings_section.dart
- lib/features/automation/presentation/system/nano_system_screen.dart
- lib/features/automation/presentation/screens/automation_settings_screen.dart (eliminado)
- lib/core/widgets/navigation/nano_nav_mode_provider.dart
- lib/core/widgets/navigation/nano_navigation_panel_gestures.part.dart
- lib/core/widgets/navigation/nano_standalone_dock_layer.dart

## Compilacion e instalacion
APK fullSideload debug arm64 compilado e instalado con adb install -r -t; Android devolvio Success. Dispositivo: OPPO CPH2557, VGL7MVFMDYQG8T55. Sin desinstalacion ni borrado de datos. SHA256: 4FE650325ADD6FF326FBE4C5AC8FBFB3D9829E8A615B978FBCDF6C501643BCEA.
Comprobacion visual pendiente. Graphify no produjo resultado y se interrumpio.
