// nano_personal_sandbox_window.dart — Simulador en vivo (Sandbox) para auditar Nano Personal.
//
// QUÉ HACE:
// Permite escribir un mensaje entrante de prueba (y remitente opcional) dentro de una ventana
// flotante Liquid Glass para inspeccionar en tiempo real cómo enruta, recupera ejemplos FTS4
// y decide `autoSend` vs `holdForApproval` el motor real de Nano Personal, sin enviar nada.
//
// CÓMO FUNCIONA:
// Ejecuta `routeConversationAgent`, consulta `PersonaRepository.instance.searchExamples` y
// evalúa `ConversationDecisionEngine().decide` con el modo de autonomía activo en `settingsProvider`.
// Libera sus `TextEditingController` en `dispose()` sin fugas de memoria.
//
// POR QUÉ EXISTE:
// Cubre la brecha de auditoría "Simulador en vivo de Nano Personal" sin alterar las 6 pestañas (< 200 líneas, SRP).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/settings_provider.dart';
import '../../../../core/widgets/nano_glass_window.dart';
import '../../engine/business/business_facts.dart';
import '../../engine/notifications/conversation_understanding.dart';
import '../../personal_agent/application/conversation_decision_engine.dart';
import '../../personal_agent/application/persona_repository.dart';
import '../../personal_agent/domain/conversation_agent_role.dart';
import '../../personal_agent/domain/conversation_autonomy_mode.dart';
import '../../personal_agent/domain/conversation_decision.dart';
import '../../personal_agent/domain/persona_example.dart';

/// Abre el simulador Liquid Glass de Nano Personal sin alterar la navegación principal.
Future<void> showNanoPersonalSandbox(BuildContext context) => showNanoGlassWindow<void>(
  context: context,
  constraints: const BoxConstraints(maxWidth: 520),
  builder: (_) => const Padding(
    padding: EdgeInsets.all(16),
    child: _NanoPersonalSandboxBody(),
  ),
);

class _NanoPersonalSandboxBody extends ConsumerStatefulWidget {
  const _NanoPersonalSandboxBody();

  @override
  ConsumerState<_NanoPersonalSandboxBody> createState() => _NanoPersonalSandboxBodyState();
}

class _NanoPersonalSandboxBodyState extends ConsumerState<_NanoPersonalSandboxBody> {
  final _senderCtrl = TextEditingController(text: 'Contacto prueba');
  final _msgCtrl = TextEditingController();
  bool _running = false;
  ConversationAgentRouting? _routing;
  ConversationDecision? _decision;
  List<PersonaExample> _examples = const [];
  String _proposedReply = '';
  String? _error;

  @override
  void dispose() {
    _senderCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _simulate() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _running) return;
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      final sender = _senderCtrl.text.trim();
      final autonomy = ConversationAutonomyModeName.fromName(
        ref.read(settingsProvider).waAutonomyMode,
      );
      final routing = routeConversationAgent(
        messageText: text,
        facts: const BusinessFacts(),
        hasRelationship: sender.isNotEmpty,
        hasActiveProduct: false,
      );
      final examples = await PersonaRepository.instance.searchExamples(text, limit: 3);
      final reply = examples.isNotEmpty ? examples.first.body.trim() : '';
      final decision = const ConversationDecisionEngine().decide(
        understanding: ConversationUnderstanding(intent: routing.role.name, reply: reply),
        context: ConversationDecisionContext(
          autonomyMode: autonomy,
          agentRole: routing.role,
          userText: text,
          senderName: sender,
        ),
      );
      if (!mounted) return;
      setState(() {
        _routing = routing;
        _examples = examples;
        _proposedReply = reply;
        _decision = decision;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Error al simular: $e');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _senderCtrl,
          decoration: const InputDecoration(labelText: 'Remitente simulado', isDense: true),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _msgCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Mensaje entrante a probar',
            hintText: 'Ej: ¿Cómo vas? ¿Estás libre hoy?',
            isDense: true,
          ),
          onSubmitted: (_) => _simulate(),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _running ? null : _simulate,
          icon: const Icon(Icons.play_arrow_rounded, size: 18),
          label: Text(_running ? 'Evaluando…' : 'Probar decisión real'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: theme.textTheme.bodySmall?.copyWith(color: colors.error)),
        ],
        if (_routing != null && _decision != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Rol: ${_routing!.role.name} · Decisión: ${_decision!.disposition.name} '
                  '(${(_decision!.confidence * 100).round()}% · riesgo ${_decision!.risk.name})',
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  _proposedReply.isEmpty
                      ? 'Sin ejemplo aprendido exacto (requeriría LLM o retención).'
                      : 'Respuesta candidata: "$_proposedReply"',
                  style: theme.textTheme.bodySmall,
                ),
                if (_decision!.reasons.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Motivos: ${_decision!.reasons.join(" · ")}',
                    style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  'Ejemplos FTS4 recuperados: ${_examples.length}',
                  style: theme.textTheme.labelSmall?.copyWith(color: colors.primary),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
