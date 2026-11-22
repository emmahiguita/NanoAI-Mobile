import 'package:flutter/material.dart';
import '../../engine/platform/whatsapp_media_share.dart';
import '../../engine/scheduling/whatsapp_compliance_stores.dart';

/// Hoja de cola guiada (1 toque por contacto) para Modo Asistido en cuentas normales.
Future<bool> showWhatsAppAssistedQueueSheet(
  BuildContext context, {
  required List<String> recipients,
  required String text,
  String? filePath,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _AssistedQueueBody(
      recipients: recipients,
      text: text,
      filePath: filePath,
    ),
  );
  return result == true;
}

class _AssistedQueueBody extends StatefulWidget {
  const _AssistedQueueBody({
    required this.recipients,
    required this.text,
    this.filePath,
  });

  final List<String> recipients;
  final String text;
  final String? filePath;

  @override
  State<_AssistedQueueBody> createState() => _AssistedQueueBodyState();
}

class _AssistedQueueBodyState extends State<_AssistedQueueBody> {
  final Set<int> _opened = <int>{};
  bool _busy = false;

  Future<void> _openRecipient(int index) async {
    if (_busy) return;
    setState(() => _busy = true);
    final target = widget.recipients[index];
    const share = WhatsAppMediaShare();
    try {
      final ok = widget.filePath == null
          ? await share.openChat(contact: target, text: widget.text, autoSend: false)
          : await share.shareFile(
              path: widget.filePath!,
              contact: target,
              caption: widget.text,
              autoSend: false,
            );
      await const SafetyAuditLog().recordDecision(
        action: 'broadcast_assisted',
        target: target,
        allowed: ok,
        reason: ok ? 'share_sheet_opened_user_confirms' : 'share_sheet_failed',
      );
      if (ok && mounted) setState(() => _opened.add(index));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.68,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Cola Asistida (${_opened.length}/${widget.recipients.length})',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(_opened.isNotEmpty),
                  child: const Text('Finalizar'),
                ),
              ],
            ),
            Text(
              'Toca cada contacto para abrir WhatsApp con el borrador listo y confirmar con 1 toque.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                itemCount: widget.recipients.length,
                itemBuilder: (_, i) {
                  final name = widget.recipients[i];
                  final done = _opened.contains(i);
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      done ? Icons.check_circle : Icons.chat_bubble_outline,
                      color: done ? Colors.green : null,
                    ),
                    title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: FilledButton.tonal(
                      onPressed: _busy ? null : () => _openRecipient(i),
                      child: Text(done ? 'Reabrir' : 'Abrir'),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
