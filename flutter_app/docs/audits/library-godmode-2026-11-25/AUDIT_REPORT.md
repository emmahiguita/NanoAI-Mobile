# Auditoría Integral GOD MODE 2026–2027 — Biblioteca, Visores, RAG y Canales Nativos

**Fecha:** 2026-11-25  
**Ámbito:** `nanoMOBILE/flutter_app` — Biblioteca documental, Visor 3D/Markdown/CSV/Código/PDF, Tienda integrada, RAG BM25, Multimedia WhatsApp y canales Android Kotlin (`dev.nanoai/pdf_text`, `com.nanoai/media_capture`).  
**Metodología:** SLOOP (Discover → Diagnose → Implement → Verify → Learn → Persist). Sin creación de tests automatizados nuevos.

---

## 1. Hallazgos Corregidos (Formato Estándar)

### LIB-001 — Corrupción de datos al editar archivos truncados (> 512 KB) o antes de terminar lectura
- **Categoría:** Integridad de datos / Lógica
- **Severidad:** P0 | **Confianza:** Alta
- **Archivo:** `lib/features/automation/presentation/business/business_document_preview_viewer.dart` (L70–130)
- **Evidencia:** `_readText()` truncaba a 512 KB añadiendo `[Vista previa truncada a 512 KB]` y `_toggleEdit()` permitía editar y sobrescribir el disco con `_loadedContent ?? ''`.
- **Causa raíz:** Ausencia de banderas `_contentLoaded` y `_isTruncated` para inhabilitar escritura sobre vistas parciales.
- **Solución:** Bloqueo explícito de edición hasta cargar y modo solo lectura para archivos `> 512 KB`.
- **Estado:** VERIFICADO ESTÁTICAMENTE / PENDIENTE DE VALIDACIÓN MANUAL.

### LIB-002 — Riesgo de OOM en RAG al leer videos/imágenes grandes en RAM para SHA-256
- **Categoría:** Memoria / Rendimiento / Estabilidad
- **Severidad:** P1 | **Confianza:** Alta
- **Archivo:** `lib/features/automation/engine/intelligence/document_library_rag.dart` y `document_vector_index.dart`
- **Evidencia:** `queryLibrary()` invocaba `_index.checkFile(doc.file.path)` (`readAsBytes()`) sobre todos los archivos incluyendo `.mp4` e imágenes, y nunca podaba rutas borradas/renombradas del índice JSON.
- **Solución:** Exclusión de `isVideo`/`isImage`, límite de `25 MB` y método `prunePaths()` al consultar toda la biblioteca.
- **Estado:** VERIFICADO ESTÁTICAMENTE / PENDIENTE DE VALIDACIÓN MANUAL.

### LIB-003 — Fuga de ciclo de vida en canal nativo PDF y crash `RejectedExecutionException` / fuga de `Bitmap` en `MediaCaptureChannelHandler`
- **Categoría:** Android / Kotlin / Memoria / Ciclo de vida
- **Severidad:** P1 | **Confianza:** Alta
- **Archivo:** `android/app/src/main/kotlin/dev/nanoai/mobile/MainActivityFeatureChannels.kt` (L53–65) y `channels/MediaCaptureChannelHandler.kt` (L39–157)
- **Evidencia:** `disposeAll()` no cerraba `pdfDocs`; `MediaCaptureChannelHandler` carecía de `@Volatile closed`, exponiendo `RejectedExecutionException` tras `shutdownNow()`, callbacks a engine destruido y fuga de `Bitmap` si `FileOutputStream` lanzaba excepción.
- **Solución:** Añadido `pdfDocs?.close(); pdfDocs = null` en `disposeAll()`; guarda `@Volatile closed`, `try/finally` con `frame?.recycle()`, borrado de temporales parciales y `Uri.parse` seguro para `file://`.
- **Estado:** COMPILACIÓN VERIFICADA (Gradle `assembleFullSideloadDebug`) / INSTALADO EN `CPH2557` / PENDIENTE DE VALIDACIÓN MANUAL.

### LIB-004 — Fugas de `TextEditingController` y `Navigator.pop` con contexto externo en 7 diálogos
- **Categoría:** Flutter / Memoria / Navegación
- **Severidad:** P1 | **Confianza:** Alta
- **Archivo:** `business_document_actions.dart`, `business_folder_actions.dart`, `conversation_pdf_viewer_actions.part.dart`, `conversation_pdf_analysis_sheet.dart`, `catalog_pdf_preview_dialog.dart`
- **Evidencia:** Controladores de texto sin `dispose()`, `actions: [Navigator.pop(context)]` usando contexto padre en lugar del modal y uso de `context` desactivado tras `Navigator.pop` en `CatalogPdfPreviewDialog`.
- **Solución:** `try/finally { controller.dispose(); }`, `actionsBuilder: (dialogContext) => ...`, helper compartido `business_library_dialog_helpers.dart` y captura previa de `rootContext`.
- **Estado:** VERIFICADO ESTÁTICAMENTE / PENDIENTE DE VALIDACIÓN MANUAL.

### LIB-005 — Resurrección de carpetas eliminadas y pérdida de extensión al renombrar archivos
- **Categoría:** Lógica de almacenamiento
- **Severidad:** P1 | **Confianza:** Alta
- **Archivo:** `business_folder_library.dart`, `business_document_library.dart`, `business_document_models.dart`
- **Evidencia:** `BusinessFolderLibrary.list()` recreaba las 6 carpetas por defecto en cada refresco; `renameDocument()` eliminaba la extensión si el usuario no la escribía; `_listCategory()` creaba directorios fantasma al leer.
- **Solución:** Sembrado de carpetas solo cuando el directorio del negocio está vacío, orden determinista, preservación automática de extensión y lectura sin creación lateral.
- **Estado:** VERIFICADO ESTÁTICAMENTE / PENDIENTE DE VALIDACIÓN MANUAL.

### LIB-006 — Timeout sin cancelación nativa en `PdfTextExtractionService` y caché ilimitada en `StoreMediaStorage`
- **Categoría:** Concurrencia / Memoria
- **Severidad:** P1 | **Confianza:** Alta
- **Archivo:** `pdf_text_extraction_service.dart`, `store_media_storage.dart`
- **Solución:** Timeout de 25 s con envío de `requestId` y `cancel` al canal nativo; caché LRU de 80 entradas en `StoreMediaStorage` sin cachear `null` y con limpieza en `deleteProductMedia`.
- **Estado:** VERIFICADO ESTÁTICAMENTE / PENDIENTE DE VALIDACIÓN MANUAL.

### LIB-007 — Overflow garantizado en tarjetas de cuadrícula, barra de herramientas, doble `X` y zombis
- **Categoría:** UI/UX / Arquitectura / Zombis
- **Severidad:** P1–P2 | **Confianza:** Alta
- **Archivo:** `business_library_file_grid.dart`, `business_library_grid_card.dart`, `business_3d_file_preview.dart`, `business_library_toolbar.dart`, `business_library_toolbar_menu.dart`, `business_library_header.dart`, `business_library_bottom_bar.dart`, `whatsapp_media_library.dart`, `business_document_csv_viewer.dart`, `business_document_preview_body.part.dart`
- **Solución:** Altura real en cuadrícula + `FittedBox`, toolbar flexible con etiquetas activas, menú flotante en cabecera con acceso directo a **Crear catálogo PDF**, `NanoWindowChrome.contentOwned` y `int.tryParse` en Multimedia WhatsApp, conexión de `BusinessDocumentCsvViewer` (con `didUpdateWidget` y `business_csv_parser.dart`) y `BusinessDocumentCodeViewer`, eliminación del zombi confirmado `business_library_folder_actions.dart` y reemplazo del color morado `#9B5CF6`.
- **Estado:** VERIFICADO ESTÁTICAMENTE / PENDIENTE DE VALIDACIÓN MANUAL.

---

## 2. Matriz Integral de Auditoría (A–Z)

| Cat. | Área | Estado |
| :--- | :--- | :--- |
| A | Bugs confirmados | 24 confirmados y corregidos en Biblioteca, Visores, Tienda, RAG y Canales nativos. |
| B | Vulnerabilidades | Corregida exposición de rutas/excepciones crudas en SnackBars/visor PDF y sanitización de nombres en renombrado PDF. |
| C | Riesgos | Restan riesgos visuales dependientes de dispositivo real (escalado tipográfico extremo, rotación rápida y permisos MediaStore). |
| D | Arquitectura | Mantenida arquitectura modular y limpia; sin nuevas dependencias. |
| E | SOLID | Extraídos `business_library_dialog_helpers.dart`, `business_csv_parser.dart` y `conversation_pdf_viewer_header.part.dart` (todos `< 200` líneas). |
| F | Lógica y algoritmos | Corregidos selección múltiple filtrada, preservación de extensión, carpetas base, parser de productos PDF y `int.tryParse` en ordenación. |
| G | Android | Corregidos `MainActivityFeatureChannels.disposeAll()` y ciclo de vida de `MediaCaptureChannelHandler`. |
| H | Linux y Android | NO APLICA al módulo Biblioteca. |
| I | JNI, C++, Rust y NDK | NO APLICA al módulo Biblioteca. |
| J | Gradle, CMake y SDK | APROBADO (`flutter build apk --debug --flavor fullSideload` → `app-fullsideload-debug.apk` en 152.6 s). |
| K | Flutter y Dart | Aprobado por `flutter analyze --no-pub lib` (`No issues found!`). |
| L | Conectividad | Revisado timeout HTTP (20 s) en `ConversationPdfViewer` y timeout nativo (25 s) en `PdfTextExtractionService`. |
| M | Memoria | Corregidas fugas de `TextEditingController`, `Bitmap.recycle()` en `finally`, caché LRU en `StoreMediaStorage` y exclusión de binarios en RAG. |
| N | Procesos | Corregido `close()` y rechazo seguro de tareas en `thumbExecutor` y `PdfTextExtractionChannelHandler`. |
| O | Rendimiento | Eliminado `existsSync()` en `build()` de `_VideoThumbnailTile`, cacheado `Future` en `StatefulWidget` y evitado SHA-256 sobre videos. |
| P | Lifecycle | Corregidos `didUpdateWidget`, `actionsBuilder`, `rootContext` y `disposeAll()`. |
| Q | Logs y observabilidad | Errores técnicos registrados vía `debugPrint` sin filtrar trazas crudas al usuario. |
| R | Verificación y validación manual | Estático aprobado; validación manual documentada en la Sección 3. |
| S | Dependencias incompatibles | SIN HALLAZGOS VERIFICABLES (no se añadieron ni alteraron dependencias). |
| T | Duplicación y redundancias | Consolidados helpers de diálogo/error y eliminado zombi `business_library_folder_actions.dart`. |
| U | Funciones faltantes | Conectados visores CSV/Código y expuesto **Crear catálogo PDF** en cabecera. |
| V | Código muerto | Eliminado `business_library_folder_actions.dart` (0 referencias en `lib/` y `test/`). |
| W | Mejoras arquitectónicas | Separación de parseo CSV, cabecera PDF y helpers de diálogo bajo `< 200` líneas. |
| X | Metodología y ciclo de vida | Aplicado SLOOP con actualización de Skill `nano-message-center-pdf-library`. |
| Y | Recomendaciones tecnológicas | Sin nuevas librerías externas necesarias; el stack actual cubre todos los requisitos. |
| Z | Roadmap de corrección | Compilado e instalado en `CPH2557` (`VGL7MVFMDYQG8T55`); siguiente paso: validación manual en dispositivo según Sección 3. |

---

## 3. Protocolo de Validación Manual Pendiente

1. **Edición segura > 512 KB**: Abrir un `.txt`/`.log` mayor a 512 KB en Biblioteca → comprobar que el botón Editar indica solo lectura y no permite sobrescribir el archivo.
2. **Carpetas y renombrado**: Eliminar o renombrar `Otros` → refrescar y verificar que no reaparece; renombrar un `.pdf` sin escribir `.pdf` → comprobar que conserva la extensión y sigue abriendo en el lector PDF.
3. **Visores integrados y cuadrícula**: Alternar a vista cuadrícula con texto ampliado y orientación horizontal (claro y oscuro) → verificar 0 overflows; abrir `Tarifario_Servicios.csv` → verificar tabla interactiva + cambio a `Raw`; editarlo y guardar → comprobar actualización inmediata.
4. **Menús y navegación**: Tocar `+` en cabecera → comprobar menú flotante con **Crear catálogo PDF**; abrir **Multimedia de WhatsApp** → comprobar una sola `X`; abrir un PDF, renombrarlo desde el visor y cerrar → verificar nombre actualizado en la lista.
5. **Canales nativos Android**: Abrir/cerrar la app durante extracción de miniaturas de video o lectura PDF → comprobar ausencia de crash en Logcat (`RejectedExecutionException` / `Reply already submitted`).
