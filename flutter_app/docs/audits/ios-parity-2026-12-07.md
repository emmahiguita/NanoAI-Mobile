# Nano Mobile en iOS · Estado de paridad

Fecha: 2026-12-07. Sustituye como referencia operativa a `ios-parity-2026-11-11.md`.
La app comparte el proyecto Flutter de Android; este documento separa lo editado,
lo verificado estáticamente y lo que exige macOS o hardware Apple.

| Área | Estado | Evidencia o pendiente |
| --- | --- | --- |
| Inferencia GGUF local | Implementada, sin compilar | `llama_cpp_dart 0.9.0-dev.12` es plugin iOS con SPM y `llama.xcframework` (iOS 14+). `IosGgufInferenceAdapter` y `runtime_ios_gguf_lifecycle.dart` ya están cableados. Falta compilar en macOS y medir Metal. |
| Toolchain | Corregida en CI, sin ejecutar | `pubspec` exige Flutter >=3.44.0. Codemagic y ambos workflows iOS pasaron a 3.50.2 con `flutter config --enable-swift-package-manager`. El SDK local 3.38.4 sigue sin servir para iOS. |
| Cámara y escaneo | Implementados, sin compilar | `NanoMediaCaptureHandler` + `NanoMediaCapturePicker` + `NanoMediaCaptureStore` atienden `com.nanoai/media_capture`: foto JPEG, escáner VisionKit, apertura y miniaturas. Registrados en `NanoChannelRegistrar` y `project.pbxproj`. |
| Red medida | Implementada, sin compilar | `NanoNetworkMeteredHandler` usa `NWPathMonitor` y publica `isMetered`, `isCellular`, `isWifi` y `online` por MethodChannel y EventChannel. `setWifiLowLatency` responde false porque no existe en iOS. |
| Miniaturas de video | Habilitadas en Dart | `StoreMediaStorage.getVideoThumbnail` ya no bloquea iOS; el canal nativo devuelve la ruta real o null. |
| Voz y audio | Implementado previamente | AVFoundation para grabación, reproducción y síntesis; reconocimiento y parciales por canales `speech` y `speech_partial`. Falta observación en dispositivo. |
| SQLite y Persona | Implementado previamente | `NanoStoreDatabase`, `NanoPersonalStore`, FTS4 de ejemplos, importaciones y aprendizaje pasivo. La auditoría de 2026-11-11 quedó desactualizada en este punto. |
| WhatsApp Web y mensajería | Implementado previamente | Persistencia canónica por secciones, paginación y esquemas `whatsapp://`, `wa.me` y ShareSheet. |
| Deep links y Siri | Implementado previamente | `nanoai://`, `NanoDeepLinkBridge` y `AppIntents` para asistente, navegador, terminal y mensajería. |
| Permisos | Implementado previamente | Micrófono, cámara, voz, fotos, contactos y ubicación; estados limitados de iOS. |
| Google Sign-In | Pendiente de configuración | No hay `GIDClientID`, URL scheme invertida ni `GoogleService-Info.plist`. Requiere cliente OAuth iOS del identificador de Runner. |
| `nanocore-kmp` | Pendiente de enlace | El módulo existe, pero no se compila como framework Kotlin/Native ni se enlaza en Runner. |
| Compilación iOS | Bloqueada | GitHub Actions no inicia el job: «an Actions budget is preventing further use» en el repo privado. Codemagic está configurado pero requiere cuenta o API token. Windows no puede compilar iOS. |
| Firma e IPA | Pendiente | Una IPA instalable exige certificado, perfil de aprovisionamiento y cuenta Apple. El flujo actual genera artefacto sin firma. |

## Verificación realizada

- Revisión estática de los cuatro archivos Swift nuevos y de sus firmas de API
  (`UIImagePickerController`, `VNDocumentCameraViewController`, `NWPathMonitor`,
  `AVAssetImageGenerator`, `UIActivityViewController`).
- Comprobación de canales: `com.nanoai/media_capture`,
  `com.nanoai/network_metered` y `com.nanoai/network_metered_events` ya tienen
  handler y registro.
- `project.pbxproj`: cuatro `PBXBuildFile`, cuatro `PBXFileReference`, alta en el
  grupo Runner y en la fase Sources con IDs únicos `74858F…0010` a `0013`.
- No se ejecutó `flutter pub get`, análisis Dart ni compilación iOS: el SDK local
  no satisface el mínimo del proyecto y no hay runner macOS disponible.

## Siguiente paso exacto

1. Elegir runner macOS: Codemagic conectado al repo, presupuesto de Actions o Mac.
2. Ejecutar `flutter pub get`, `pod install` y `flutter build ios --release --no-codesign`.
3. Si el build falla, revisar primero la integración SPM de `llama_cpp_dart` y la
   versión de Xcode del runner (el workflow fija Xcode 26.3).
4. Instalar en iPhone y validar: foto, escaneo, miniatura, política de red,
   dictado, síntesis, SQLite y deep links.
