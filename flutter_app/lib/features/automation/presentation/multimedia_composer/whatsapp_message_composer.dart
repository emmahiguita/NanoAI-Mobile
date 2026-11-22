import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../application/broadcast_history_provider.dart';
import '../../application/whatsapp_contacts_service.dart';
import '../../domain/broadcast_history_record.dart';
import '../../engine/platform/whatsapp_media_share.dart';
import '../../engine/scheduling/whatsapp_compliance_stores.dart';
import '../../engine/scheduling/whatsapp_safety_layer.dart';
import 'nano_multimedia_composer.dart';
import 'nano_multimedia_dispatcher.dart';
import 'whatsapp_assisted_queue_sheet.dart';

/// Abre el mismo editor desde Mensajería, una notificación o el búho (< 199 líneas).
abstract final class WhatsAppMessageComposer {
  static const _channel = MethodChannel('com.nanoai/share');
  static bool _open = false;
  static bool _sending = false;

  /// Resuelve el paquete de WhatsApp instalado (prefiere Personal; usa Business si es el único).
  static Future<String> _resolveTargetPackage() async {
    final pkgs = await WhatsAppContactsService().getInstalledWhatsAppPackages();
    if (pkgs['personal'] != true && pkgs['business'] == true) {
      return 'com.whatsapp.w4b';
    }
    return 'com.whatsapp';
  }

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
          final safety = WhatsAppSafetyLayer.instance;
          await safety.ensureLoaded();
          if (safety.isKillSwitchActive) {
            report('Interruptor de emergencia activo. Desactívalo para enviar.');
            return false;
          }
          final rawRecipients = draft.recipients
              .map((name) => name.trim())
              .where((name) => name.isNotEmpty)
              .toSet()
              .toList();
          final recipients = rawRecipients
              .where((name) => !safety.isOptedOut(name))
              .toList();
          if (recipients.length < rawRecipients.length) {
            final excluded = rawRecipients.length - recipients.length;
            report('Se omitieron $excluded contacto(s) en lista Opt-Out.');
          }
          if (recipients.isEmpty) return false;
          final path = draft.filePath;
          _sending = true;
          lastDispatchMs = now;
          try {
            if (safety.dispatchMode == WhatsAppDispatchMode.assistedShare) {
              final bool opened;
              if (recipients.length > 1 && context.mounted) {
                opened = await showWhatsAppAssistedQueueSheet(
                  context,
                  recipients: recipients,
                  text: draft.whatsAppText,
                  filePath: path,
                );
              } else {
                const share = WhatsAppMediaShare();
                final first = recipients.first;
                opened = path == null
                    ? await share.openChat(contact: first, text: draft.whatsAppText, autoSend: false)
                    : await share.shareFile(path: path, contact: first, caption: draft.whatsAppText, autoSend: false);
                await const SafetyAuditLog().recordDecision(
                  action: 'broadcast_assisted',
                  target: first,
                  allowed: opened,
                  reason: opened ? 'share_sheet_opened_user_confirms' : 'share_sheet_failed',
                );
              }
              await BroadcastHistoryRepository.instance.saveRecord(
                BroadcastHistoryRecord(
                  id: 'bc_${DateTime.now().millisecondsSinceEpoch}',
                  createdAt: DateTime.now(),
                  text: draft.text,
                  headline: draft.headline,
                  recipients: recipients,
                  filePath: path,
                  status: opened ? 'completed' : 'failed',
                  outcomes: [
                    for (final r in recipients)
                      {'recipient': r, 'status': opened ? 'whatsapp_opened' : 'failed'},
                  ],
                ),
              );
              return opened;
            }

            final targetPkg = await _resolveTargetPackage();
            final result = await _channel.invokeMapMethod<String, dynamic>(
              path == null ? 'sendToRecipients' : 'sendMediaToRecipients',
              {
                'recipients': recipients,
                'package': targetPkg,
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
            final sentCount = rawOutcomes
                .where((m) => m['status'] == 'sent' || m['status'] == 'sent_silent')
                .length;
            final allSent = sentCount > 0 && sentCount == recipients.length;
            final hasSent = sentCount > 0;
            final status = allSent ? 'completed' : (hasSent ? 'partial' : 'failed');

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

            if (allSent) return true;
            if (hasSent) {
              report('Acción despachada a $sentCount de ${recipients.length} destinatarios. Revisa el historial.');
              return true;
            }
            const rejectedBeforeSend = {'invalid', 'ambiguous', 'not_linked', 'resolved', 'file_error'};
            if (rawOutcomes.isNotEmpty &&
                rawOutcomes.every((entry) => rejectedBeforeSend.contains(entry['status']))) {
              report('Revisa los destinatarios o el archivo antes de enviar.');
            } else {
              report('Envío incompleto. Revisa WhatsApp o reintenta.');
            }
            return false;
          } on PlatformException catch (error) {
            if (error.code == 'accessibility_disabled' || error.code == 'unsupported_distribution') {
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
