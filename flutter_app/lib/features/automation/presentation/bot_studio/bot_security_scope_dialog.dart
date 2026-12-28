// bot_security_scope_dialog.dart — Modal de Scope Allowlist e Historial SHA-256 de auditorías.
// QUÉ HACE: Permite gestionar los dominios/hosts autorizados (Rules of Engagement) y consultar
//   el historial criptográfico SHA-256 de auditorías ejecutadas en Bot Studio.
// CÓMO FUNCIONA: Lee y muta [BotSecurityScopeStore] en un modal Liquid Glass compacto.
// POR QUÉ EXISTE: Provee gobernanza visible y auditable sin inflar BotTestDialog (< 200L SRP).
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../application/bot/bot_security_scope_store.dart';
import '../../application/bot/purple_evidence_store.dart';
import '../../domain/bot/security_lab_models.dart';
import 'bot_security_evidence_list.dart';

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
  List<String> _denied = const [];
  SecurityEnvironment _env = SecurityEnvironment.production;
  List<PurpleRunRecord> _purpleRuns = const [];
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
    final store = BotSecurityScopeStore.instance;
    final s = await store.listScope();
    final d = await store.listDenyHosts();
    final env = await store.getEnvironment();
    final p = await PurpleEvidenceStore.listRuns();
    final e = await store.listEvidence();
    if (mounted) setState(() { _scope = s; _denied = d; _env = env; _purpleRuns = p; _evidence = e; });
  }

  Future<void> _setEnv(SecurityEnvironment env) async {
    final updated = await BotSecurityScopeStore.instance.setEnvironment(env);
    if (mounted) setState(() => _env = updated);
  }

  Future<void> _addHost() async {
    final text = _hostCtrl.text.trim();
    if (text.isEmpty) return;
    final store = BotSecurityScopeStore.instance;
    if (text.startsWith('!')) {
      final updated = await store.addDenyHost(text);
      _hostCtrl.clear();
      if (mounted) setState(() => _denied = updated);
      return;
    }
    final updated = await store.addScopeHost(text);
    _hostCtrl.clear();
    if (mounted) setState(() => _scope = updated);
  }

  Future<void> _removeHost(String host, {bool deny = false}) async {
    final store = BotSecurityScopeStore.instance;
    if (deny) {
      final updated = await store.removeDenyHost(host);
      if (mounted) setState(() => _denied = updated);
      return;
    }
    final updated = await store.removeScopeHost(host);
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
            const Padding(
              padding: EdgeInsets.only(right: 36, bottom: 4),
              child: Text(
                'Scope Autorizado & Evidencia',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              _scope.isEmpty
                  ? 'Modo fail-closed activo: agrega tus dominios autorizados (o !dominio para Deny Rule).'
                  : 'Scope activo (${_env.code}): solo se auditan hosts permitidos y se bloquean Deny Rules.',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            SegmentedButton<SecurityEnvironment>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                for (final env in SecurityEnvironment.values)
                  ButtonSegment(
                    value: env,
                    label: Text(env.code, style: const TextStyle(fontSize: 11)),
                  ),
              ],
              selected: {_env},
              onSelectionChanged: (sel) => _setEnv(sel.first),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _hostCtrl,
              onSubmitted: (_) => _addHost(),
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Permitir: midominio.com · Excluir: !admin.midominio.com',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                suffixIcon: IconButton(
                  tooltip: 'Agregar al Scope',
                  icon: Icon(NanoIcons.addCircle, color: scheme.primary),
                  onPressed: _addHost,
                ),
              ),
            ),
            if (_scope.isNotEmpty || _denied.isNotEmpty) ...[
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
                  for (final host in _denied)
                    InputChip(
                      label: Text('!$host', style: TextStyle(fontSize: 11.5, color: scheme.error)),
                      onDeleted: () => _removeHost(host, deny: true),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            BotSecurityEvidenceList(
              purpleRuns: _purpleRuns,
              evidence: _evidence,
            ),
          ],
        ),
      ),
    );
  }
}
