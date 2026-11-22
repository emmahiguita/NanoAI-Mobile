import 'package:flutter/material.dart';

import '../../personal_agent/domain/persona_response_option.dart';
import '../automation_visual_theme.dart';

/// Mantiene la expansión asociada al diálogo y el tono junto a su variante.
class NanoPersonalExampleResponses extends StatefulWidget {
  const NanoPersonalExampleResponses({super.key, required this.responses});

  final List<PersonaResponseOption> responses;

  @override
  State<NanoPersonalExampleResponses> createState() =>
      _NanoPersonalExampleResponsesState();
}

class _NanoPersonalExampleResponsesState
    extends State<NanoPersonalExampleResponses> {
  bool _expanded = false;

  /// Evita columnas horizontales de ancho fijo para respuestas o tonos largos.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final responses = widget.responses;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Respuestas configuradas',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: visual.textMuted,
          ),
        ),
        const SizedBox(height: 4),
        for (final response in _expanded ? responses : responses.take(3))
          _ResponseRow(response: response),
        if (responses.length > 3)
          TextButton.icon(
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
            label: Text(
              _expanded
                  ? 'Mostrar menos'
                  : 'Ver ${responses.length - 3} respuestas más',
            ),
          ),
      ],
    );
  }
}

/// Muestra el tono y si la opción está habilitada incluso con texto ampliado.
class _ResponseRow extends StatelessWidget {
  const _ResponseRow({required this.response});

  final PersonaResponseOption response;

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final details = [
      if (response.tone.isNotEmpty && response.tone != 'cotidiana')
        response.tone,
      if (!response.enabled) 'Pausada',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('•', style: TextStyle(color: visual.accent)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '“${response.text}”',
                  style: TextStyle(
                    color: response.enabled ? visual.text : visual.textMuted,
                    fontSize: 13,
                  ),
                ),
                if (details.isNotEmpty)
                  Text(
                    details.join(' · '),
                    style: TextStyle(color: visual.textMuted, fontSize: 12),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
