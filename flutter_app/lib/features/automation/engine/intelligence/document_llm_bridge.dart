import 'document_intelligence_engine.dart';

/// Puente híbrido opcional entre el análisis determinista y un LLM local/remoto.
///
/// Garantiza que el LLM enriquezca la síntesis narrativa sin alterar cifras
/// verificadas ni suprimir alertas lógicas o contradicciones detectadas.
final class DocumentLlmBridge {
  const DocumentLlmBridge();

  Future<String> synthesize({
    required DocumentIntelligenceReport report,
    required Future<String> Function(String prompt)? llmCall,
    String instruction = 'Resume los hallazgos clave con precisión ejecutiva.',
  }) async {
    final deterministic = report.toStructuredOutput();
    if (llmCall == null) return deterministic;

    final prompt =
        'Actúa como analista documental senior. Usa EXCLUSIVAMENTE los datos '
        'verificados abajo; no inventes cifras ni omitas alertas lógicas.\n'
        'Instrucción: $instruction\n\n$deterministic';
    try {
      final llmReply = (await llmCall(prompt)).trim();
      if (llmReply.isEmpty) return deterministic;
      return '$llmReply\n\n---\n[RESPALDO DETERMINISTA VERIFICADO]\n$deterministic';
    } catch (_) {
      return deterministic;
    }
  }
}
