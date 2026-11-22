// camera_capture_backend.dart — Puerto puro de dominio para captura de fotografías.
//
// QUÉ HACE:
// Declara la entidad [CapturedPhoto] y el contrato [CameraCaptureBackend] sin
// depender de `MethodChannel`, Android ni plugins concretos.
//
// CÓMO FUNCIONA:
// La implementación concreta [AndroidCameraCaptureBackend] vive en `infrastructure/`.
//
// POR QUÉ:
// Mantiene la capa `domain/` 100% pura y testeable en aislamiento (Clean Architecture).
library;

class CapturedPhoto {
  const CapturedPhoto({
    required this.path,
    required this.name,
    required this.sizeBytes,
  });

  final String path;
  final String name;
  final int sizeBytes;
}

abstract interface class CameraCaptureBackend {
  Future<CapturedPhoto?> capturePhoto();
}
