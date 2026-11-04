import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'nano_multimedia_composer_modal.dart';
import 'nano_multimedia_dispatcher.dart';

/// Abre el mismo editor desde Mensajeria, una notificacion o el buho.
abstract final class WhatsAppMessageComposer {
  static const _channel = MethodChannel('com.nanoai/share');
  static bool _open = false;
  static bool _sending = false;

  /// La seleccion de destinatarios y el boton Enviar pertenecen al editor.
  static Future<void> show(
    BuildContext context, {
    String title = 'Difusión por WhatsApp',
    String? initialText,
  }) async {
    if (_open || _sending || !context.mounted) return;
    _open = true;
    final messenger = ScaffoldMessenger.maybeOf(context);
    var attempted = false;
    void report(String message) {
      if (messenger?.mounted == true) {
        messenger!.showSnackBar(SnackBar(content: Text(message)));
      }
    }

    try {
      await NanoMultimediaComposerModal.show(
        context,
        title: title,
        initialText: initialText,
        dispatcher: FunctionalMultimediaDispatcher((draft) async {
          if (_sending || !draft.canDispatch) return false;
          if (attempted) {
            report(
              'Revisa el intento anterior en WhatsApp antes de volver a enviar.',
            );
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
          attempted = true;
          try {
            final result = await _channel.invokeMapMethod<String, dynamic>(
              path == null ? 'sendToRecipients' : 'sendMediaToRecipients',
              {
                'recipients': recipients,
                if (path == null)
                  'text': draft.text
                else ...{
                  'path': path,
                  'caption': draft.text,
                },
              },
            );
            if (result?['ok'] == true) return true;
            final outcomes = result?['outcomes'];
            const rejectedBeforeSend = {
              'invalid',
              'ambiguous',
              'not_linked',
              'resolved',
              'file_error',
            };
            if (outcomes is List &&
                outcomes.isNotEmpty &&
                outcomes.every(
                  (entry) =>
                      entry is Map &&
                      rejectedBeforeSend.contains(entry['status']),
                )) {
              attempted = false;
              report('Revisa los destinatarios o el archivo antes de enviar.');
            } else {
              report('Envío incompleto. Revisa los chats antes de repetirlo.');
            }
            return false;
          } on PlatformException catch (error) {
            if (error.code == 'accessibility_disabled' ||
                error.code == 'unsupported_distribution') {
              attempted = false;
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
