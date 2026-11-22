import 'package:flutter/material.dart';
import '../../engine/scheduling/whatsapp_compliance_stores.dart';
import '../../engine/scheduling/whatsapp_safety_layer.dart';

part 'nano_whatsapp_audit_dialog.part.dart';

/// QUÉ HACE: Panel modal para controlar KillSwitch, Modo de envío y lista Opt-Out.
Future<void> showWhatsAppSafetySheet(BuildContext context) async {
  await WhatsAppSafetyLayer.instance.ensureLoaded();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _WhatsAppSafetySheetBody(),
  );
}

class _WhatsAppSafetySheetBody extends StatefulWidget {
  const _WhatsAppSafetySheetBody();

  @override
  State<_WhatsAppSafetySheetBody> createState() =>
      _WhatsAppSafetySheetBodyState();
}

class _WhatsAppSafetySheetBodyState extends State<_WhatsAppSafetySheetBody> {
  final _optOutController = TextEditingController();
  final _safety = WhatsAppSafetyLayer.instance;

  @override
  void dispose() {
    _optOutController.dispose();
    super.dispose();
  }

  Future<void> _addOptOut() async {
    final raw = _optOutController.text.trim();
    if (raw.isEmpty) return;
    await _safety.addOptOut(raw);
    _optOutController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.shield_outlined, color: scheme.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Seguridad y Control WhatsApp',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showWhatsAppSafetyAuditDialog(context),
                  icon: const Icon(Icons.history_rounded, size: 17),
                  label: const Text('Bitácora'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<bool>(
              valueListenable: _safety.killSwitchListenable,
              builder: (_, active, __) => SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: active,
                title: const Text('Interruptor de emergencia (Kill Switch)'),
                subtitle: Text(
                  active
                      ? 'Envíos automáticos y difusiones detenidos.'
                      : 'Permite despachos respetando límites y cadencia.',
                ),
                onChanged: (v) => _safety.setKillSwitch(v),
              ),
            ),
            const Divider(height: 20),
            Text(
              'Preferencia de flujo',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            SegmentedButton<WhatsAppDispatchMode>(
              segments: const [
                ButtonSegment(
                  value: WhatsAppDispatchMode.automatic,
                  label: Text('Automático'),
                ),
                ButtonSegment(
                  value: WhatsAppDispatchMode.assistedShare,
                  label: Text('Asistido (1 toque)'),
                ),
              ],
              selected: {_safety.dispatchMode},
              onSelectionChanged: (v) async {
                await _safety.setDispatchMode(v.first);
                if (mounted) setState(() {});
              },
            ),
            const SizedBox(height: 14),
            Text(
              'Exclusiones Opt-Out (no enviar mensajes)',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _optOutController,
                    decoration: const InputDecoration(
                      hintText: 'Nombre o teléfono a excluir...',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _addOptOut(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _addOptOut,
                  child: const Text('Excluir'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<Set<String>>(
              valueListenable: _safety.optOutListenable,
              builder: (_, items, __) {
                if (items.isEmpty) {
                  return Text(
                    'Sin contactos excluidos. También se agregan automáticamente si responden "STOP" o "baja".',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  );
                }
                final sorted = items.toList()..sort();
                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final entry in sorted)
                      InputChip(
                        label: Text(entry, style: theme.textTheme.labelSmall),
                        visualDensity: VisualDensity.compact,
                        onDeleted: () => _safety.removeOptOut(entry),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
