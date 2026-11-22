// business_profile_policy.dart
//
// Evalúa FAQ y políticas de entrega a humano antes de redactar una respuesta.
// No ejecuta herramientas declaradas: esas solo pueden correr mediante ToolRouter.

import 'business_profile.dart';
import 'business_text_matcher.dart';

typedef BusinessProfilePolicyReply = ({
  String text,
  List<String> suggestions,
  bool needsHuman,
});

BusinessProfilePolicyReply? resolveBusinessProfilePolicy(
  String message,
  BusinessProfile profile,
) {
  if (!profile.isConfigured) return null;
  final normalized = normalizeText(message);
  if (normalized.isEmpty) return null;

  // Las acciones bloqueadas nunca se delegan al modelo ni se simulan.
  for (final blocked in profile.blockedAutomation) {
    if (_matchesAny(normalized, _signals[blocked] ?? const [])) {
      return (
        text: profile.handoffMessage,
        suggestions: const ['Hablar con un asesor', 'Consultar horarios'],
        needsHuman: true,
      );
    }
  }

  // Las reglas HANDOFF se activan únicamente con señales explícitas conocidas.
  for (final rule in profile.rules) {
    if (rule.action.toUpperCase() != 'HANDOFF') continue;
    if (_matchesAny(normalized, _signals[rule.condition] ?? const [])) {
      return (
        text: profile.handoffMessage,
        suggestions: const ['Dejar mensaje', 'Ver información del negocio'],
        needsHuman: true,
      );
    }
  }

  // 1. Coincidencia directa por frase clave en FAQ guardadas por el propietario.
  for (final faq in profile.faq) {
    if (faq.answer.trim().isEmpty) continue;
    for (final pattern in faq.questionPatterns) {
      final key = normalizeText(pattern);
      if (key.isNotEmpty && normalized.contains(key)) {
        return (
          text: faq.answer,
          suggestions: const ['Ver servicios', 'Hablar con un asesor'],
          needsHuman: false,
        );
      }
    }
  }

  // 2. Comprensión léxica ultrarrápida (< 1ms, sin LLM) por tokens significativos
  // sobre patrones y contenido textual de las FAQ de la empresa.
  final msgTokens = tokenizeText(normalized)
      .where((t) => t.length >= 4 && !_faqStopwords.contains(t))
      .toSet();
  if (msgTokens.isNotEmpty) {
    var bestAnswer = '';
    var bestScore = 0.0;
    for (final faq in profile.faq) {
      if (faq.answer.trim().isEmpty) continue;
      final patternTokens = faq.questionPatterns
          .expand((p) => tokenizeText(normalizeText(p)))
          .where((t) => t.length >= 4 && !_faqStopwords.contains(t))
          .toSet();
      final answerTokens = tokenizeText(normalizeText(faq.answer))
          .where((t) => t.length >= 4 && !_faqStopwords.contains(t))
          .toSet();
      final patHits = msgTokens.intersection(patternTokens).length;
      final ansHits = msgTokens.intersection(answerTokens).length;
      final score = (patHits * 2.0) + (ansHits * 0.75);
      final threshold = patternTokens.length == 1 ? 2.0 : 2.5;
      if (score >= threshold && score > bestScore) {
        bestScore = score;
        bestAnswer = faq.answer;
      }
    }
    if (bestAnswer.isNotEmpty) {
      return (
        text: bestAnswer,
        suggestions: const ['Ver servicios', 'Hablar con un asesor'],
        needsHuman: false,
      );
    }
  }
  return null;
}

const _faqStopwords = <String>{
  'como', 'cual', 'cuales', 'cuando', 'donde', 'para', 'porque', 'tienen',
  'tiene', 'hacer', 'quiero', 'saber', 'informacion', 'sobre', 'ustedes',
  'puedo', 'puede', 'estan', 'esta', 'este', 'esto', 'esos', 'esas',
};

bool _matchesAny(String message, List<String> signals) =>
    signals.any((signal) => message.contains(normalizeText(signal)));

const _signals = <String, List<String>>{
  'DIAGNOSIS': ['diagnóstico', 'qué tengo', 'qué enfermedad'],
  'PRESCRIPTION': ['receta', 'recétame', 'medicamento debo tomar'],
  'SENSITIVE_MEDICAL_DATA': ['historia clínica', 'resultado médico'],
  'MEDICAL_ADVICE': ['síntomas', 'diagnóstico', 'tratamiento', 'medicamento'],
  'COMPLAINT': ['queja', 'reclamo', 'mal servicio'],
  'BILLING': ['cobro incorrecto', 'facturación', 'me cobraron'],
  'CANCELLATION': ['cancelar servicio', 'dar de baja', 'cancelación'],
};
