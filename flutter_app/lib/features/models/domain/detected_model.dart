/// Formato de archivo de modelo detectado universalmente en el almacenamiento del dispositivo.
///
/// Solo [DetectedModelFormat.gguf] con cabecera binaria válida es ejecutable directamente
/// por nanortime; el resto (LiteRT, MNN, SafeTensors, ONNX, GGML, Ollama) se reporta
/// honestamente con su formato y origen real.
enum DetectedModelFormat { gguf, safetensors, onnx, litert, mnn, ggml, ollama }

/// Modelo encontrado por el escaneo universal (Rust FFI en PC o SAF en móvil) sin copias.
class DetectedModel {
  final String name;
  final int sizeBytes; // -1 cuando el provider no reporta tamaño
  final String uri; // content uri persistible del documento (SAF) o file:// en PC
  final DetectedModelFormat format;
  final bool magicOk; // magic "GGUF" verificado en los primeros 4 bytes

  /// Path absoluto del filesystem (escáner Rust PC o MANAGE_EXTERNAL_STORAGE).
  final String? path;

  /// Origen legible detectado por el escáner universal (ej. `LM Studio`, `Ollama`, `HuggingFace`, `NanoAI`).
  final String? source;

  const DetectedModel({
    required this.name,
    required this.sizeBytes,
    required this.uri,
    required this.format,
    required this.magicOk,
    this.path,
    this.source,
  });

  /// Etiqueta corta y legible del formato real para chips de UI.
  String get formatBadge => switch (format) {
    DetectedModelFormat.gguf => 'GGUF',
    DetectedModelFormat.litert => 'LiteRT',
    DetectedModelFormat.mnn => 'MNN',
    DetectedModelFormat.safetensors => 'SafeTensors',
    DetectedModelFormat.onnx => 'ONNX',
    DetectedModelFormat.ggml => 'GGML',
    DetectedModelFormat.ollama => 'Ollama',
  };

  /// Usable por el motor si es un GGUF validado, un manifiesto Ollama resoluble a blob GGUF
  /// o un paquete LiteRT-LM ejecutable (`litert-lm` en PC / JNI en Android).
  bool get usable =>
      ((format == DetectedModelFormat.gguf && magicOk) ||
          format == DetectedModelFormat.ollama ||
          format == DetectedModelFormat.litert) &&
      (sizeBytes < 0 || sizeBytes >= 24);
}
