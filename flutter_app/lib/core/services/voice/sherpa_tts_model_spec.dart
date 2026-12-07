// sherpa_tts_model_spec.dart — Descriptor de modelo TTS para el worker de síntesis.
//
// QUÉ HACE: define el tipo de modelo offline (VITS, Piper-VITS o Supertonic) y sus
// rutas/parámetros para que [SherpaTtsWorker] construya la config correcta.
// CÓMO FUNCIONA: [key] identifica la combinación exacta; el backend compara keys para
// re-spawnear el isolate solo cuando cambia la voz. POR QUÉ: una sola API de worker
// para 3 familias de modelos (< 60 líneas).
library;

enum SherpaTtsModelKind { vits, piper, supertonic }

class SherpaTtsModelSpec {
  const SherpaTtsModelSpec({
    required this.kind,
    this.modelPath = '',
    this.tokensPath = '',
    this.lexiconPath = '',
    this.dataDir = '',
    this.durationPredictor = '',
    this.textEncoder = '',
    this.vectorEstimator = '',
    this.vocoder = '',
    this.ttsJson = '',
    this.unicodeIndexer = '',
    this.voiceStyle = '',
    this.sid = 0,
    this.lang = 'es',
  });

  final SherpaTtsModelKind kind;
  final String modelPath;
  final String tokensPath;
  final String lexiconPath;
  final String dataDir;
  final String durationPredictor;
  final String textEncoder;
  final String vectorEstimator;
  final String vocoder;
  final String ttsJson;
  final String unicodeIndexer;
  final String voiceStyle;
  final int sid;
  final String lang;

  /// Identidad única de la combinación modelo+archivos (para comparar workers).
  String get key => kind == SherpaTtsModelKind.supertonic
      ? '${kind.name}|$durationPredictor|$textEncoder|$vectorEstimator|$vocoder|$ttsJson'
      : '${kind.name}|$modelPath|$tokensPath|$lexiconPath|$dataDir';
}
