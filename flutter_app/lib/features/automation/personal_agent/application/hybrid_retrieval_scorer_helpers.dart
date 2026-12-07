// hybrid_retrieval_scorer_helpers.dart — Pesos y utilidades léxicas para [HybridRetrievalScorer].
//
// QUÉ HACE:
// Define la estructura de pesos [HybridScorerWeights] y los helpers puros de normalización
// de saludos iniciales (`stripLeadingGreeting`) y solapamiento léxico Jaccard (`computeLexicalOverlap`).
//
// CÓMO FUNCIONA:
// Opera sin estado sobre textos ya normalizados para mantener el scoring multi-señal
// rápido (< 1 ms) y determinista.
//
// POR QUÉ EXISTE:
// Mantiene `hybrid_retrieval_scorer.dart` estrictamente por debajo de 200 líneas (SRP).
library;

/// Pesos calibrables de las señales de recuperación híbrida en Nano Personal.
final class HybridScorerWeights {
  final double exact;
  final double storedVariant;
  final double fts;
  final double lexical;
  final double semantic;
  final double intent;
  final double context;

  const HybridScorerWeights({
    this.exact = 0.25,
    this.storedVariant = 0.25,
    this.fts = 0.10,
    this.lexical = 0.10,
    this.semantic = 0.15,
    this.intent = 0.10,
    this.context = 0.05,
  });
}

/// Elimina un saludo inicial opcional ("hola Juan, ...") para comparar el núcleo del turno.
String stripLeadingGreeting(String text) => text.trim().replaceFirst(
  RegExp(
    r'^(?:hola|hol|ola|holi|holaa|hey|hi|buenas\s+(?:tardes|noches)|buen(?:os)?\s+d[ií]as|buenas|qu[eé]\s+m[aá]s|quiubo)\b(?:\s+[A-ZÁÉÍÓÚÑ][a-záéíóúñ]+,)?[\s,¡!¿?]*',
    caseSensitive: false,
  ),
  '',
);

/// Calcula solapamiento Jaccard sobre tokens significativos (`length > 2`).
double computeLexicalOverlap(String a, String b) {
  if (a.isEmpty || b.isEmpty) return 0.0;
  final setA = a.split(' ').where((t) => t.length > 2).toSet();
  final setB = b.split(' ').where((t) => t.length > 2).toSet();
  if (setA.isEmpty || setB.isEmpty) return 0.0;
  final inter = setA.intersection(setB).length;
  final union = setA.union(setB).length;
  return union > 0 ? inter / union : 0.0;
}
