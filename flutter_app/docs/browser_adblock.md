# Bloqueo integrado de Nano Browser

Implementación: 10 de noviembre de 2026.

## Flujo

1. Antes de crear el WebView, Nano compila EasyList y EasyPrivacy mediante
   `adblock` 0.13.5, el motor Rust de Brave, sin su modo single-thread.
2. El primer inicio funciona con las listas incluidas. Los siguientes usan una
   generación guardada y validada, o vuelven a las listas incluidas si está dañada.
3. Android entrega subrecursos a Rust antes de continuar su descarga. Una
   coincidencia devuelve una respuesta 204 vacía; las excepciones ABP se respetan.
   No se descargan recursos con HEAD para decidir si bloquearlos.
4. En iOS se convierte la sintaxis ABP al JSON nativo de WebKit, incluidas
   excepciones ordenadas. NanoBrowserAdblockHandler compila antes de aplicar,
   conserva las reglas anteriores ante errores y confirma la aplicación antes de
   registrar el controlador o cargar páginas. El puente Kotlin del plugin entrega
   solicitudes Android al motor Rust.
5. YouTube recibe además scripts al comenzar el documento. El interceptor limpia
   respuestas del reproductor y devuelve la respuesta original si no puede
   procesarla, sin repetir peticiones de red.
6. Al navegar se comprueba la antigüedad. Pasadas 24 horas se descargan ambas
   listas oficiales por HTTPS. No hay timers, servicios de fondo ni extensiones.
   Un fallo conserva las reglas locales y limita reintentos a uno por hora.
7. La compilación ocurre en otro isolate. Solo se sustituye el motor después de
   compilar; la caché se escribe mediante un archivo temporal y rename.
8. PiP comparte el mismo motor y scripts. Los popups OAuth conservan su política
   de autenticación y añaden el interceptor Android; iOS hereda reglas del padre.
9. El bloqueo permanece activo incluso con preferencias antiguas de pausa.
   Los controles de ahorro de datos, cookies y huella digital siguen separados.

## Correcciones contrastadas

- No había dependencia ni puente de Brave Rust, ni descarga de listas completas.
- El wrapper fetch de YouTube podía repetir una petición fallida. Ya no reenvía
  solicitudes y conserva el cuerpo y metadatos de respuestas sin modificar.
- XHR podía dejar propiedades permanentes en una instancia reutilizada. El
  bloqueo ahora usa una respuesta data: local y el ciclo nativo de XHR.
- La expresión original de subdominios tenía el escape correcto: se conserva.
- La sincronización de reglas se serializa por controlador y omite opciones
  idénticas, para no recompilar grandes listas WebKit por cada navegación.

## Límites comprobables

- No se promete eliminar todos los anuncios, ni ausencia de bugs.
- Android WebView no expone siempre el tipo ni el iniciador exacto de un recurso.
  Se usan encabezados Fetch y, en su ausencia, tipo inferido por URL.
- Los service workers se filtran cuando Android soporta la interceptación y
  permite relacionar Referer/Origin con una pestaña Nano. Sin origen no se inventa
  una asociación ni se afectan consumidores ajenos del WebView.
- WebKit admite un subconjunto de la sintaxis ABP. Se rechazan conversiones
  vacías o superiores a 150.000 reglas, sin truncar excepciones.
- Los anuncios insertados en el propio vídeo y cambios posteriores de YouTube
  pueden escapar. Los scripts complementan el bloqueo de red; saltar u ocultar
  un anuncio no demuestra por sí solo ahorro de datos.
- Las solicitudes ya atendidas por cachés de página no son nuevas descargas.
- Las métricas cuentan respuestas bloqueadas y acciones de scripts. No equivalen
  a bytes ahorrados medidos; WebKit no proporciona un contador por cada regla.

## Construcción

- `hook/build.dart` compila con Cargo y empaqueta native assets para Flutter,
  sin depender del análisis de depfiles Windows con rutas que contienen espacios.
- `native/Cargo.lock` y Rust 1.97.1 fijan las dependencias.
- Android usa arm64 y linker NDK API 26, coherente con minSdk de Nano.
  Comando: `flutter build apk --debug --flavor fullSideload --target-platform android-arm64 --no-pub`.
  Es necesario indicar arm64: los valores predeterminados de Flutter incluyen
  arquitecturas adicionales que este producto no distribuye.
- iOS necesita macOS, Xcode y el destino Rust correspondiente al dispositivo o
  simulador. La integración iOS no se puede compilar ni observar desde Windows.
- Se requiere Rust instalado en el equipo que compile Nano.

## Fuentes

- Motor: https://github.com/brave/adblock-rust
- API fijada: https://docs.rs/adblock/0.13.5/adblock/
- Puentes: https://inappwebview.dev/docs/webview/content-blockers/
- Listas y licencia: https://easylist.to/pages/licence.html
- Atribuciones incluidas: `assets/config/nano_adblock_notice.txt`.

## Verificación de esta entrega

- Editado: integración Flutter/Rust, puente Swift y preparación de WebViews.
- Revisión estática: `dart analyze lib/features/browser hook/build.dart` sin incidencias.
- Rust: `cargo check --locked --quiet`, salida 0.
- JavaScript YouTube: `node --check`, salida 0, sin ejecutar el script.
- Compilado: APK Android fullSideload debug arm64, salida 0.
- Inspección del APK: incluye libnano_adblock.so, EasyList, EasyPrivacy y atribuciones.
- Inspección ELF: exporta load/check/free y tiene segmentos LOAD alineados a 16 KiB.
- Revisión independiente: corregidas ventanas sin protección en iOS, carreras de
  instalación SW y actualización, cobertura PiP y recuperación de sesión.
- No instalado; no observado en dispositivo. No se crean ni ejecutan pruebas,
  benchmarks ni recorridos móviles. No se certifica eficacia en YouTube por compilar.
- iOS revisado estáticamente; pendiente compilar y observar en macOS/iPhone.
- Registros locales: `build/adblock-verification/android-build-verified.log`.

## Inventario de fuentes de esta entrega

Los archivos fuente propios cumplen el límite de 199 líneas. Configuraciones,
lockfiles y listas de terceros se contabilizan aparte.

| Archivo (relativo a flutter_app) | Líneas |
| --- | ---: |

| `hook/build.dart` | 85 |
| `native/src/lib.rs` | 75 |
| `ios/Runner/NanoBrowserAdblockHandler.swift` | 132 |
| `ios/Runner/NanoChannelRegistrar.swift` | 44 |
| `lib/features/browser/application/browser_adblock_provider.dart` | 72 |
| `lib/features/browser/application/browser_privacy_shield_notifier.dart` | 144 |
| `lib/features/browser/domain/browser_adblock_network_interceptor.dart` | 152 |
| `lib/features/browser/domain/browser_adblock_yt_skipper.dart` | 141 |
| `lib/features/browser/domain/browser_youtube_ad_audio_guard.dart` | 69 |
| `lib/features/browser/domain/browser_adblock_scripts.dart` | 72 |
| `lib/features/browser/domain/browser_privacy_shield_rules.dart` | 155 |
| `lib/features/browser/domain/browser_shield_user_scripts.dart` | 36 |
| `lib/features/browser/domain/browser_webkit_filter_rules.dart` | 25 |
| `lib/features/browser/infrastructure/browser_adblock_service.dart` | 124 |
| `lib/features/browser/infrastructure/browser_brave_bindings.dart` | 72 |
| `lib/features/browser/infrastructure/browser_filter_store.dart` | 137 |
| `lib/features/browser/infrastructure/browser_request_blocker.dart` | 90 |
| `lib/features/browser/infrastructure/browser_service_worker_blocker.dart` | 58 |
| `lib/features/browser/infrastructure/browser_shield_controller_sync.dart` | 105 |
| `lib/features/browser/infrastructure/browser_shield_settings_patch.dart` | 12 |
| `lib/features/browser/infrastructure/browser_webkit_bridge.dart` | 49 |
| `lib/features/browser/infrastructure/browser_webview_settings_factory.dart` | 135 |
| `lib/features/browser/presentation/widgets/browser_adblock_status_view.dart` | 40 |
| `lib/features/browser/presentation/widgets/browser_webview_request_handler.dart` | 31 |
| `lib/features/browser/presentation/widgets/browser_webview_surface.dart` | 182 |
| `lib/features/browser/presentation/widgets/browser_webview_initial_scripts.dart` | 43 |
| `lib/features/browser/presentation/widgets/browser_webview_creation_handler.dart` | 57 |
| `lib/features/browser/presentation/widgets/browser_privacy_shield_sheet.dart` | 139 |
| `lib/features/browser/presentation/widgets/browser_privacy_shield_toggles.dart` | 119 |
| `lib/features/browser/presentation/widgets/browser_pip_webview.dart` | 143 |
| `lib/features/browser/presentation/widgets/browser_oauth_popup_layer.dart` | 181 |
| `lib/features/browser/presentation/widgets/browser_oauth_protected_webview.dart` | 64 |

Configuración: pubspec.yaml/lock, native/Cargo.toml/lock, rust-toolchain.toml,
native/.gitignore e ios/Runner.xcodeproj/project.pbxproj. Datos: las dos listas
originales y nano_adblock_notice.txt dentro de assets/config. Esta documentación
registra alcance y evidencia; no sustituye la validación de ejecución pendiente.
