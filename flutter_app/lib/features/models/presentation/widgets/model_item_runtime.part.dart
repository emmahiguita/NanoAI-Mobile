// QUÉ: metadatos del catálogo separados por responsabilidad.
// CÓMO: extiende el DTO sin modificar archivos ni seleccionar motores.
// POR QUÉ: mantiene una sola clasificación y archivos breves.
part of 'model_catalog_types.dart';

extension ModelItemRuntime on UnifiedModelItem {
  static bool get _ggufOnlyHost =>
      Platform.isIOS ||
      Platform.isWindows ||
      Platform.isLinux ||
      Platform.isMacOS;

  /// QUÉ: determina si el modelo (de catálogo o detectado en SD/SAF) puede cargarse en Nano.
  /// CÓMO: acepta GGUF válidos de almacenamiento local (`detected?.usable == true`) y modelos de
  ///       catálogo con runtime conectado (`gguf`, `litertlm`, `mnn`, `whisper`).
  ///       En iOS y escritorio, solo GGUF y Whisper tienen motor nativo.
  /// POR QUÉ: habilita el botón "Cargar" en modelos `.gguf` y evita ofrecer motores exclusivos de Android.
  bool get runtimeReady {
    if (!isCatalog) return detected?.usable == true;
    final cat = catalog!;
    final n = cat.name.toLowerCase();
    if (cat.kind == ModelKind.llm) {
      if (_ggufOnlyHost) return cat.backendType == ModelBackendType.gguf;
      return cat.backendType == ModelBackendType.gguf ||
          cat.backendType == ModelBackendType.litertlm ||
          cat.backendType == ModelBackendType.mnn ||
          cat.backendType == ModelBackendType.cactus;
    }
    if (cat.kind == ModelKind.voiceStt) {
      return cat.backendType == ModelBackendType.gguf && n.contains('whisper');
    }
    // El chat entrega OCR/etiquetas como texto: ningún VLM recibe aquí
    // los bytes de imagen. El archivo instalado no integra esa ruta.
    return false;
  }

  String get runtimeLabel {
    if (runtimeReady) {
      if (!isCatalog) return 'GGUF local · listo para cargar';
      return catalog!.isVoiceStt
          ? 'Ruta de transcripción conectada'
          : 'Ruta de texto conectada · requiere carga';
    }
    if (isCatalog &&
        _ggufOnlyHost &&
        catalog!.kind == ModelKind.llm &&
        catalog!.backendType != ModelBackendType.gguf) {
      final host = Platform.isIOS ? 'iOS' : 'PC';
      return 'Solo Android (${catalog!.backendType.name.toUpperCase()}) · usa GGUF en $host';
    }
    if (categoryKey == 'local') {
      return 'GGUF local · tipo de tarea no identificado';
    }
    if (categoryKey == 'rag') {
      return 'Especializado · motor RAG pendiente';
    }
    if (categoryKey == 'agentes') {
      return 'Especializado · sin carga conversacional';
    }
    if (categoryKey.startsWith('voz')) {
      return 'Especializado · adaptador pendiente';
    }
    if (categoryKey == 'vision') {
      return 'VLM catalogado · entrada de imagen al chat pendiente';
    }
    if (categoryKey == 'ocr') {
      return 'PaddleOCR catalogado · runtime propio pendiente';
    }
    return 'Catálogo · runtime no verificado';
  }
}
