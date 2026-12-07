# Nano Mobile en iOS · Auditoría de paridad

La interfaz se ejecuta en el mismo proyecto Flutter de Android. Se conservaron los componentes y tokens de Nano. La auditoría distingue lo implementado en código de lo que requiere verificación en un dispositivo Apple.

| Área | Hallazgo y corrección | Verificación pendiente |
| --- | --- | --- |
| Arranque oscuro | Los storyboards abrían con fondo claro. Ahora usan el fondo de Nano desde el arranque. Flutter adapta el contraste de la barra de estado al tema y reserva el modo inmersivo para Android. | Arranque en frío, tema oscuro y cambio de orientación en iPhone y iPad. |
| Navegación y animación | Las páginas personalizadas omitían la transición Cupertino configurada en el tema. Las rutas revisadas ahora usan esa transición en iOS. La animación del cambio de tema respeta Reducir movimiento. | Gesto Atrás, cancelación del gesto y retorno con teclado abierto. |
| Voz | Swift devolvía un booleano al iniciar dictado y enviaba mapas de parciales. Ahora Flutter recibe texto parcial y final. El adaptador resuelve cancelación, libera el micrófono y usa AVFoundation para grabación, reproducción y síntesis. | Permisos rechazados, interrupciones de audio, dictado, notas y síntesis en hardware. |
| Permisos y percepción | Ajustes iOS muestra micrófono, voz, cámara y fototeca. El contrato de visión conecta clasificación local de imágenes con Apple Vision. Face ID y acceso a la red local tienen textos de permiso. | Estados de permisos reales y etiquetas sobre una imagen conocida. |
| SQLite | El canal no implementaba los métodos de secciones que Flutter invocaba. Se añadieron a la base existente y se sacó la E/S del hilo de interfaz. Studio crea bases y tablas, limita resultados y devuelve errores de consultas. | Actualizar una instalación con datos y abrir una base importada. |
| Historial de WhatsApp Web | iOS no implementaba persistencia ni paginación. Los lotes verificados por el lector compartido ahora se escriben junto con la cobertura en SQLite. La página usa la cuenta, el alias, el tiempo y el ID del mensaje. | Vincular una cuenta real, cerrar Nano, reabrir, paginar y verificar aislamiento con otra cuenta. |
| Mensajería y adjuntos | La fuente Android ya no bloquea el Centro al abrirlo en iOS. Flutter comparte los visores. La captura Web actual aporta texto con identidad verificable. | Importación y apertura de archivos en iOS. Los adjuntos de chats Web requieren evidencia del proveedor. |
| Inferencia | El supervisor iOS devolvía éxito sin arrancar un motor. El selector distingue motores de Android y destinos de red configurables. | Inferencia real contra un proveedor autorizado y, por separado, desarrollo del backend local de iOS. |
| Kotlin Multiplatform | El módulo existente no está integrado en Runner ni en Android y el puente de inferencia iOS está pendiente. Los contratos ejecutables siguen en Flutter y Swift. | Compilar y enlazar un framework Kotlin/Native real antes de convertirlo en dependencia. |
| Compilación y firma | Runner incluye los Swift nuevos y enlaza SQLite. El flujo macOS prepara Rust y genera un artefacto iOS sin firma. | Ejecutar el flujo en macOS/Xcode. Una IPA instalable requiere firma y aprovisionamiento. |

El historial canónico y la persistencia por secciones funcionan como contratos distintos. El índice FTS de Persona, las asignaciones normalizadas y el aprendizaje pasivo del backend Android todavía requieren sus adaptadores iOS. Google Sign-In requiere un cliente OAuth iOS para el identificador de Runner y su URL de retorno.

iOS restringe la lectura de notificaciones y el control de aplicaciones ajenas. La mensajería Web, las integraciones remotas autorizadas y los traspasos que confirma el usuario tienen contratos propios y deben verificarse por separado.
