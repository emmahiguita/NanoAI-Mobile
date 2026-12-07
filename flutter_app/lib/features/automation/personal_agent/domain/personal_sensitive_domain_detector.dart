/// QUÉ HACE:
/// Detecta mensajes entrantes de alto riesgo (bancario, legal y médico) para Nano Personal.
///
/// CÓMO FUNCIONA:
/// Evalúa patrones deterministas de alta precisión sobre alertas bancarias/transferencias,
/// avisos legales/citaciones y urgencias médicas para devolver [PersonalAction.requireHuman].
///
/// POR QUÉ:
/// Evita que Nano Personal responda automáticamente en asuntos financieros, legales o de salud
/// donde un error de contexto puede perjudicar al dueño, manteniendo el analizador < 200 líneas.
library;

import 'personal_action_policy.dart';

abstract final class PersonalSensitiveDomainDetector {
  static final _bankingAlert = RegExp(
    r'\b(?:compra\s+aprobada|transferencia\s+(?:realizada|recibida|exitosa|rechazada)|'
    r'retiro\s+de\s+efectivo|cargo\s+a\s+tu\s+tarjeta|pago\s+rechazado|'
    r'saldo\s+insuficiente|bloqueo\s+(?:de\s+)?(?:tu\s+)?(?:cuenta|tarjeta)|'
    r'movimiento\s+inusual|nequi|daviplata|bancolombia|davivienda|bbva)\b'
    r'.*(?:\$|cop|usd|tarjeta|cuenta|clave|transacci[oó]n|aprobada|rechazad[oa]|bloquead[oa])',
    caseSensitive: false,
  );

  static final _legalNotice = RegExp(
    r'\b(?:citaci[oó]n\s+(?:judicial|legal)|demanda\s+(?:civil|penal|laboral)|'
    r'tutela|derecho\s+de\s+petici[oó]n|notificaci[oó]n\s+judicial|'
    r'juzgado|fiscal[ií]a|comisar[ií]a\s+de\s+familia|embargo|orden\s+judicial|'
    r'requerimiento\s+legal|audiencia\s+de\s+conciliaci[oó]n)\b',
    caseSensitive: false,
  );

  static final _medicalUrgency = RegExp(
    r'\b(?:urgencias|sala\s+de\s+urgencias|hospitalizad[oa]|en\s+la\s+cl[ií]nica|'
    r'ambulancia|accidente\s+grave|cirug[ií]a\s+de\s+urgencia|'
    r'resultados?\s+de\s+(?:biopsia|laboratorio|examen\s+m[eé]dico)|'
    r'cita\s+m[eé]dica\s+urgente|me\s+desmay[eé]|infarto)\b',
    caseSensitive: false,
  );

  /// Devuelve una [PersonalDecision] con `requireHuman` si detecta un dominio sensible.
  static PersonalDecision? detect(String text) {
    if (text.trim().isEmpty) return null;

    if (_bankingAlert.hasMatch(text)) {
      return const PersonalDecision(
        domain: PersonalDomain.banking,
        intent: PersonalIntent.bankAlert,
        turnState: PersonalTurnState.waitingForUser,
        action: PersonalAction.requireHuman,
        requiresHuman: true,
        reason:
            'Alerta financiera o movimiento bancario detectado: requiere atención del dueño.',
      );
    }

    if (_legalNotice.hasMatch(text)) {
      return const PersonalDecision(
        domain: PersonalDomain.legal,
        intent: PersonalIntent.legalNotice,
        turnState: PersonalTurnState.waitingForUser,
        action: PersonalAction.requireHuman,
        requiresHuman: true,
        reason:
            'Aviso o citación legal detectada: requiere atención directa del dueño.',
      );
    }

    if (_medicalUrgency.hasMatch(text)) {
      return const PersonalDecision(
        domain: PersonalDomain.medical,
        intent: PersonalIntent.unknown,
        turnState: PersonalTurnState.waitingForUser,
        action: PersonalAction.requireHuman,
        requiresHuman: true,
        reason:
            'Situación o urgencia médica detectada: escalado inmediato al dueño.',
      );
    }

    return null;
  }
}
