import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../application/broadcast_history_provider.dart';
import '../../domain/broadcast_history_record.dart';
import 'nano_multimedia_composer.dart';
import 'nano_multimedia_dispatcher.dart';

/// Abre el mismo editor desde Mensajería, una notificación o el búho.
abstract final class WhatsAppMessageComposer {
  static const _channel = MethodChannel('com.nanoai/share');
  static bool _open = false;
  static bool _sending = false;

  /// La selección de destinatarios y el botón Enviar pertenecen al editor.
  static Future<void> show(
    BuildContext context, {
    String title = 'Difusión por WhatsApp',
    String? initialText,
  }) async {
    if (_open || _sending || !context.mounted) return;
    _open = true;
    final messenger = ScaffoldMessenger.maybeOf(context);
    var lastDispatchMs = 0;
    void report(String message) {
      if (messenger?.mounted == true) {
        messenger!.showSnackBar(SnackBar(content: Text(message)));
      }
    }

    try {
      await NanoMultimediaComposer.showChat(
        context,
        title: title,
        initialText: initialText,
        dispatcher: FunctionalMultimediaDispatcher((draft) async {
          if (_sending || !draft.canDispatch) return false;
          final now = DateTime.now().millisecondsSinceEpoch;
          if (now - lastDispatchMs < 2000) {
            report('Por favor espera un momento antes de volver a enviar.');
            return false;
          }
          final recipients = draft.recipients
              .map((name) => name.trim())
              .where((name) => name.isNotEmpty)
              .toSet()
              .toList();
          if (recipients.isEmpty) return false;
          final path = draft.filePath;
          _sending = true;
          lastDispatchMs = now;
          try {
            final result = await _channel.invokeMapMethod<String, dynamic>(
              path == null ? 'sendToRecipients' : 'sendMediaToRecipients',
              {
                'recipients': recipients,
                if (path == null)
                  'text': draft.whatsAppText
                else ...{
                  'path': path,
                  'caption': draft.whatsAppText,
                },
              },
            );
            final rawOutcomes =
                (result?['outcomes'] as List?)
                    ?.whereType<Map<dynamic, dynamic>>()
                    .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
                    .toList() ??
                const [];
            final ok = result?['ok'] == true;
            final hasSent = rawOutcomes.any(
              (m) => m['status'] == 'sent' || m['status'] == 'sent_silent',
            );
            final status = ok ? 'completed' : (hasSent ? 'partial' : 'failed');

            await BroadcastHistoryRepository.instance.saveRecord(
              BroadcastHistoryRecord(
                id: 'bc_${DateTime.now().millisecondsSinceEpoch}',
                createdAt: DateTime.now(),
                text: draft.text,
                headline: draft.headline,
                recipients: recipients,
                filePath: path,
                status: status,
                outcomes: rawOutcomes,
              ),
            );

            if (ok) return true;
            const rejectedBeforeSend = {
              'invalid',
              'ambiguous',
              'not_linked',
              'resolved',
              'file_error',
            };
            if (rawOutcomes.isNotEmpty &&
                rawOutcomes.every(
                  (entry) => rejectedBeforeSend.contains(entry['status']),
                )) {
              report('Revisa los destinatarios o el archivo antes de enviar.');
            } else {
              report('Envío incompleto. Revisa WhatsApp o reintenta.');
            }
            return false;
          } on PlatformException catch (error) {
            if (error.code == 'accessibility_disabled' ||
                error.code == 'unsupported_distribution') {
              report(error.message ?? 'El envío no está disponible.');
            } else {
              report('No se pudo confirmar el envío. Revisa WhatsApp.');
            }
            return false;
          } catch (_) {
            report('No se pudo confirmar el envío. Revisa WhatsApp.');
            return false;
          } finally {
            _sending = false;
          }
        }),
      );
    } finally {
      _open = false;
    }
  }
}
