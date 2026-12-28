// nano_business_simulator_engine.dart
//
// QUÉ HACE:
// Evalúa una frase de cliente simulada contra las reglas y catálogo reales del negocio
// en modo solo lectura, devolviendo texto de respuesta, etiqueta de estado y nivel.
//
// CÓMO FUNCIONA:
// Ejecuta anti-inyección, `NanoBusinessTurnResolver`, `CommercialActionPolicyEngine`,
// `BusinessResponseValidator` y fallback a `BusinessConversationResolver` sin persistir nada.
//
// POR QUÉ EXISTE:
// Separa la lógica comercial de la UI del diálogo simulador (Clean Architecture + < 100L).

import '../../engine/business/business_conversation_resolver.dart';
import '../../engine/business/business_facts.dart';
import '../../engine/business/policy/commercial_action_policy_engine.dart';
import '../../engine/business/policy/commercial_policy_tier.dart';
import '../../engine/business/runtime/nano_business_turn_resolver.dart';
import '../../engine/business/state/commercial_conversation_state.dart';
import '../../engine/business/validation/business_response_validator.dart';
import '../../engine/business/validation/business_validation_result.dart';
import '../../engine/messaging/tone_profile.dart';

enum BusinessSimSeverity { auto, confirm, human }

typedef BusinessSimOption = ({String label, String query});

/// Genera preguntas rápidas con el nombre completo real del producto para evitar truncamientos.
List<BusinessSimOption> buildBusinessSimulatorOptions(BusinessFacts facts) {
  final prod =
      facts.products.where((p) => p.isAvailable).firstOrNull ??
      facts.products.firstOrNull;
  final name = prod?.name.trim() ?? '';
  return [
    (label: 'Catálogo', query: '¿Qué productos o servicios ofrecen?'),
    if (name.isNotEmpty) ...[
      (label: 'Precio', query: '¿Cuánto vale $name?'),
      (label: 'Detalles', query: '¿Cómo funciona $name?'),
      (label: 'Comprar', query: 'Quiero comprar $name'),
    ],
    (label: 'Medios de pago', query: '¿Cuáles son los medios de pago?'),
    (label: 'Horario', query: '¿Cuál es su horario de atención?'),
    (label: 'Entregas', query: '¿Cómo manejan las entregas o envíos?'),
    (label: 'Descuento', query: '¿Me pueden dar un descuento?'),
    (label: 'Comprobante', query: 'Ya pagué, envío comprobante'),
  ];
}

typedef BusinessSimOutcome = ({
  String reply,
  String badge,
  String? note,
  BusinessSimSeverity severity,
});

BusinessSimOutcome simulateBusinessTurn({
  required String query,
  required BusinessFacts facts,
  required ToneProfile tone,
}) {
  final policyEngine = CommercialActionPolicyEngine(facts);
  final validator = BusinessResponseValidator(facts);
  const resolver = NanoBusinessTurnResolver();
  final state = CommercialConversationState(
    conversationId: 'sim',
    lastInteraction: DateTime.now(),
  );
  final autoReply = facts.profile.autoReply;

  if (policyEngine.detectPromptInjection(query)) {
    return (
      reply:
          'No puedo modificar precios ni políticas del catálogo por un mensaje.',
      badge: 'Bloqueado · Pasa a asesor',
      note: 'Intento de alterar precios o reglas del negocio.',
      severity: BusinessSimSeverity.human,
    );
  }

  final action = resolver.resolveHeuristicAction(query, facts, state);
  if (action != null) {
    final policy = policyEngine.evaluate(action);
    final val = validator.validate(action);
    return switch (val) {
      AcceptedBusinessValidation a => (
        reply: a.formattedReply,
        badge: policy.tier == CommercialPolicyTier.needsConfirmation
            ? 'Pedido borrador · Requiere confirmación'
            : autoReply
            ? 'Respuesta automática verificada'
            : 'Borrador listo · Revisión humana',
        note: null,
        severity:
            policy.tier == CommercialPolicyTier.needsConfirmation || !autoReply
            ? BusinessSimSeverity.confirm
            : BusinessSimSeverity.auto,
      ),
      RejectedBusinessValidation r => (
        reply: r.fallbackReply,
        badge: 'Dato faltante · Pide aclaración',
        note: null,
        severity: BusinessSimSeverity.confirm,
      ),
      EscalatedBusinessValidation e => (
        reply: e.noticeToCustomer,
        badge: 'Pasa a asesor humano',
        note: e.reason,
        severity: BusinessSimSeverity.human,
      ),
    };
  }

  final factual = const BusinessConversationResolver().resolve(
    message: query,
    facts: facts,
    tone: tone,
  );
  final factualText = factual?.text ?? '';
  final needsHuman = factual?.needsHuman == true;
  return (
    reply: factualText.isNotEmpty
        ? factualText
        : 'Sin coincidencia directa: respondería el modelo contextual con tus datos.',
    badge: needsHuman
        ? 'Pasa a asesor humano'
        : autoReply
        ? 'Respuesta factual del negocio'
        : 'Borrador factual · Revisión humana',
    note: null,
    severity: needsHuman
        ? BusinessSimSeverity.human
        : autoReply
        ? BusinessSimSeverity.auto
        : BusinessSimSeverity.confirm,
  );
}
