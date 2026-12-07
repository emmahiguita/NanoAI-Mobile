/// Selección de cuenta y envío de archivos de WhatsApp (SRP, < 199 líneas).
///
/// QUÉ HACE:
/// Valida que el paquete solicitado (`com.whatsapp` o `com.whatsapp.w4b`) coincida con
/// la cuenta del contacto y ejecuta el flujo `shareFile` supervisado por [WhatsAppSendMonitor].
///
/// CÓMO FUNCIONA:
/// Resuelve el contacto real con [WhatsAppContactResolver] y sólo habilita envío directo
/// cuando el JID está acreditado por metadatos de WhatsApp.
///
/// POR QUÉ EXISTE:
/// Extrae la responsabilidad de adjuntos de [WhatsAppToolHandler] manteniendo ambos < 199 líneas.
library;

import '../../../domain/whatsapp_contact.dart';
import '../../platform/whatsapp_media_share.dart';
import '../../platform/whatsapp_send_monitor.dart';
import '../../voice/execution_cancellation.dart';
import '../tool_call.dart';
import 'whatsapp_contact_resolver.dart';

/// Una orden para WhatsApp personal no debe terminar en Business por los
/// metadatos de agenda. Una discrepancia exige aclaración antes de compartir.
String? whatsAppFileAccount(ToolCall call, WhatsAppContact contact) {
  final requested = call.args?['packageName']?.toString();
  if (requested != null &&
      !const {'com.whatsapp', 'com.whatsapp.w4b'}.contains(requested)) {
    throw const FormatException(
      'La cuenta solicitada no corresponde a WhatsApp instalado.',
    );
  }
  if (requested != null &&
      contact.packageName.isNotEmpty &&
      requested != contact.packageName) {
    throw const FormatException(
      'El contacto está asociado a otra cuenta de WhatsApp. Confirma personal o Business.',
    );
  }
  return requested ??
      (contact.packageName.isEmpty ? null : contact.packageName);
}

/// Ejecuta el envío de un archivo local a un contacto o grupo verificado de WhatsApp.
Future<String> executeWhatsAppFileShare({
  required ToolCall call,
  required WhatsAppMediaShare share,
  required WhatsAppContactResolver contactResolver,
  ExecutionCancellationToken? cancellation,
}) async {
  String str(String key) => (call.args?[key] ?? '').toString().trim();
  final contactQ = str('contact').isNotEmpty ? str('contact') : (call.selectorArg ?? '');
  final path = str('path').isNotEmpty ? str('path') : (call.textArg ?? '');
  final caption = str('caption');

  if (contactQ.isEmpty) return '[error] Falta especificar el contacto destinatario.';
  if (path.isEmpty) return '[error] No se especificó la ruta del archivo a compartir.';

  final resolved = await contactResolver.resolve(contactQ);
  if (resolved == null) {
    return '[error] No se encontró el contacto "$contactQ" en la agenda del dispositivo.';
  }

  final targetPackage = whatsAppFileAccount(call, resolved);
  Future<bool> launch() => share.shareFile(
    path: path,
    contact: resolved.isWhatsAppVerified && resolved.jid.isNotEmpty
        ? resolved.jid
        : resolved.number,
    recipientName: resolved.name,
    recipientKind: resolved.isGroup ? 'group' : 'direct',
    recipientVerified: resolved.isWhatsAppVerified,
    packageName: targetPackage,
    caption: caption,
    autoSend: true,
  );
  final bool ok;
  try {
    ok = resolved.isWhatsAppVerified
        ? await WhatsAppSendMonitor().launchAndWait(
            launch,
            cancellation: cancellation,
            recipient: resolved.name,
            action: 'Enviar archivo',
            packageName: targetPackage ?? 'com.whatsapp',
          )
        : await launch();
  } on WhatsAppAutomationFailure catch (error) {
    return '[error] ${error.message}';
  } on WhatsAppOutcomeUnknown catch (error) {
    return '[timeoutOutcomeUnknown] ${error.reason}';
  }

  if (ok && resolved.isWhatsAppVerified) {
    return '[completedUnverified] Clic del archivo y regreso a Nano observados para "${resolved.name}"; entrega no confirmada.';
  }
  return ok
      ? '[completedUnverified] Flujo de archivo abierto para "${resolved.name}" (${resolved.number}); el clic y la entrega no están verificados.'
      : '[error] No se pudo iniciar el envío del archivo a "${resolved.name}".';
}
