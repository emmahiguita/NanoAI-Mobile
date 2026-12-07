// bot_security_scope_dialog.dart — Modal de Scope Allowlist e Historial SHA-256 de auditorías.
// QUÉ HACE: Permite gestionar los dominios/hosts autorizados (Rules of Engagement) y consultar
//   el historial criptográfico SHA-256 de auditorías ejecutadas en Bot Studio.
// CÓMO FUNCIONA: Lee y muta [BotSecurityScopeStore] en un modal Liquid Glass compacto.
// POR QUÉ EXISTE: Provee gobernanza visible y auditable sin inflar BotTestDialog (< 200L SRP).
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../application/bot/bot_security_scope_store.dart';

/// Modal Liquid Glass para configurar Scope autorizado y revisar evidencias SHA-256.
class BotSecurityScopeDialog extends StatefulWidget {
  const BotSecurityScopeDialog({super.key});

  static Future<void> show(BuildContext context) => showNanoGlassWindow<void>(
        context: context,
        constraints: const BoxConstraints(maxWidth: 460),
        builder: (_) => const BotSecurityScopeDialog(),
      );

  @override
  State<BotSecurityScopeDialog> createState() => _BotSecurityScopeDialogState();
}

class _BotSecurityScopeDialogState extends State<BotSecurityScopeDialog> {
  final _hostCtrl = TextEditingController();
  List<String> _scope = const [];
  List<SecurityEvidenceEntry> _evidence = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await BotSecurityScopeStore.instance.listScope();
    final e = await BotSecurityScopeStore.instance.listEvidence();
    if (mounted) setState(() { _scope = s; _evidence = e; });
  }

  Future<void> _addHost() async {
    final text = _hostCtrl.text.trim();
    if (text.isEmpty) return;
    final updated = await BotSecurityScopeStore.instance.addScopeHost(text);
    _hostCtrl.clear();
    if (mounted) setState(() => _scope = updated);
  }

  Future<void> _removeHost(String host) async {
    final updated = await BotSecurityScopeStore.instance.removeScopeHost(host);
    if (mounted) setState(() => _scope = updated);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final insets = MediaQuery.of(context).viewInsets;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, insets.bottom + 14),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Scope Autorizado & Evidencia',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Text(
              _scope.isEmpty
                  ? 'Sin restricción activa. Agrega tus dominios para bloquear objetivos fuera de alcance.'
                  : 'Modo estricto activo: solo se auditan los hosts listados y sus subdominios.',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _hostCtrl,
              onSubmitted: (_) => _addHost(),
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Ej: example.com o api.midominio.com',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                suffixIcon: IconButton(
                  tooltip: 'Agregar al Scope',
                  icon: Icon(Icons.add_circle_rounded, color: scheme.primary),
                  onPressed: _addHost,
                ),
              ),
            ),
            if (_scope.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final host in _scope)
                    InputChip(
                      label: Text(host, style: const TextStyle(fontSize: 11.5)),
                      onDeleted: () => _removeHost(host),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Ledger de Evidencias SHA-256 (${_evidence.length})',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            if (_evidence.isEmpty)
              Text(
                'Aún no hay auditorías registradas.',
                style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              )
            else
              for (final item in _evidence.take(5))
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
                      Text(
                        'Nota ${item.grade} · ${item.target} · ${item.tools}',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: scheme.primary),
                      ),
                      Text(
                        'SHA-256: ${item.sha256Hex.substring(0, 20)}…',
                        style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
