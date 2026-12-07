/// Modelos de resultado y citas de conocimiento web para Nano Mobile.
///
/// QUÉ HACE:
/// Define [WebSourceCitation] y [WebKnowledgeResult] junto con el formateador Markdown
/// `toChatResponse()` para presentar hallazgos contrastados en la conversación.
///
/// CÓMO FUNCIONA:
/// Estructura resúmenes, puntos destacados y enlaces verificables de múltiples proveedores.
///
/// POR QUÉ EXISTE:
/// Aísla los modelos de dominio de búsqueda web bajo SRP (< 199 líneas).
library;

/// Cita de una fuente web consultada.
class WebSourceCitation {
  final String title;
  final String url;
  final String providerName;

  const WebSourceCitation({
    required this.title,
    required this.url,
    required this.providerName,
  });
}

/// Resultado estructurado de una consulta de conocimiento en internet.
class WebKnowledgeResult {
  final String query;
  final String title;
  final String summary;
  final List<String> snippets;
  final String? sourceUrl;
  final List<WebSourceCitation> citations;
  final bool found;

  const WebKnowledgeResult({
    required this.query,
    required this.title,
    required this.summary,
    this.snippets = const [],
    this.sourceUrl,
    this.citations = const [],
    this.found = true,
  });

  /// Formatea el resultado en Markdown listo para renderizarse en el chat de Nano.
  String toChatResponse() {
    if (!found || (summary.isEmpty && snippets.isEmpty)) {
      return '### 🌐 Búsqueda Web: "$query"\n\n'
          'No se encontró información concluyente en las fuentes consultadas en internet. '
          'Intenta reformular los términos de búsqueda.';
    }

    final buffer = StringBuffer('### 🌐 $title\n\n');
    if (summary.isNotEmpty) {
      buffer.writeln(summary);
      buffer.writeln();
    }

    if (snippets.isNotEmpty) {
      buffer.writeln('**Puntos destacados:**');
      for (final s in snippets.take(4)) {
        buffer.writeln('• $s');
      }
      buffer.writeln();
    }

    if (citations.length >= 2) {
      buffer.writeln('🔍 *Fuentes contrastadas (${citations.length}):*');
      for (final c in citations) {
        buffer.writeln('• ${c.providerName}: [${c.title}](${c.url})');
      }
    } else if (citations.length == 1) {
      final c = citations.first;
      buffer.writeln(
        '🔍 *Fuente consultada (fuente única):* ${c.providerName} — ${c.url}',
      );
    } else if (sourceUrl != null && sourceUrl!.isNotEmpty) {
      buffer.writeln('🔍 *Fuente consultada:* $sourceUrl');
    }

    return buffer.toString().trim();
  }
}
