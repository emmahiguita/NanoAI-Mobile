// bot_security_evidence_list.dart — Vista compacta del Ledger SHA-256 y corridas Purple Team.
//
// QUÉ HACE:
// Renderiza las corridas recientes de [PurpleEvidenceStore] y las entradas del Ledger
// SHA-256 de [BotSecurityScopeStore] dentro de [BotSecurityScopeDialog].
//
// CÓMO FUNCIONA:
// Widget stateless puro y compacto usando los tokens actuales de `Theme.of(context).colorScheme`.
//
// POR QUÉ EXISTE:
// Mantiene `bot_security_scope_dialog.dart` limpio y < 165 líneas sin duplicar tarjetas (< 85L).
library;

import 'package:flutter/material.dart';
import '../../application/bot/bot_security_scope_store.dart';
import '../../domain/bot/security_lab_models.dart';

/// Sección unificada de evidencias Purple Team (SQLite) y Ledger SHA-256.
class BotSecurityEvidenceList extends StatelessWidget {
  const BotSecurityEvidenceList({
    super.key,
    required this.purpleRuns,
    required this.evidence,
  });

  final List<PurpleRunRecord> purpleRuns;
  final List<SecurityEvidenceEntry> evidence;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Purple AI Lab (${purpleRuns.length})',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        if (purpleRuns.isEmpty)
          Text(
            'Sin corridas aún. Ejecuta "Purple AI Lab" en el Auditor.',
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          )
        else
          for (final run in purpleRuns.take(3))
            _tile(
              scheme,
              title: '${run.environment.code} · ${run.summary}',
              subtitle: '${run.runId} · SHA-256: ${run.sha256Hex.substring(0, 16)}…',
            ),
        const SizedBox(height: 10),
        Text(
          'Ledger de Evidencias SHA-256 (${evidence.length})',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        if (evidence.isEmpty)
          Text(
            'Aún no hay auditorías registradas.',
            style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
          )
        else
          for (final item in evidence.take(4))
            _tile(
              scheme,
              title: 'Nota ${item.grade} · ${item.target} · ${item.tools}',
              subtitle: 'SHA-256: ${item.sha256Hex.substring(0, 20)}…',
            ),
      ],
    );
  }

  Widget _tile(ColorScheme scheme, {required String title, required String subtitle}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: scheme.primary)),
            Text(subtitle, style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant)),
          ],
        ),
      );
}
