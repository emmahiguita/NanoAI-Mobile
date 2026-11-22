/// Etiquetado de origen no confiable (taint tracking) para memoria, RAG y mensajes externos.
library;

/// Delimita datos externos para evitar indirect prompt injection sobre herramientas mutantes.
abstract final class UntrustedMemoryGuard {
  static const String openTag = '[UNTRUSTED_EXTERNAL_DATA';
  static const String closeTag = '[/UNTRUSTED_EXTERNAL_DATA]';

  /// Envuelve texto proveniente de WhatsApp, web o PDFs indicando origen no confiable.
  static String wrap(String content, {required String source}) {
    final cleanSource = source.replaceAll('"', '').trim();
    final safeBody = content
        .replaceAll(openTag, '[EXTERNAL_DATA')
        .replaceAll(closeTag, '[/EXTERNAL_DATA]');
    return '$openTag source="$cleanSource"]\n$safeBody\n$closeTag';
  }

  /// Indica si un contexto contiene datos externos marcados como no confiables.
  static bool containsUntrusted(String text) => text.contains(openTag);
}
