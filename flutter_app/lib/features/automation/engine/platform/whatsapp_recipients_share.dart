import 'package:flutter/services.dart';

/// Error tipado de canal al despachar envíos multi-destinatario por WhatsApp.
final class WhatsAppShareChannelException implements Exception {
  const WhatsAppShareChannelException(this.code, this.message);
  final String code;
  final String? message;
}

/// Fachada de transporte para envíos multi-destinatario en WhatsApp (`com.nanoai/share`).
///
/// **QUÉ HACE:**
/// Invoca `sendToRecipients` (texto) o `sendMediaToRecipients` (archivo + caption)
/// devolviendo los resultados tipados por destinatario sin exponer [MethodChannel] en UI.
///
/// **CÓMO FUNCIONA:**
/// Cuando [throwOnPlatformError] es verdadero lanza [WhatsAppShareChannelException] con
/// el código real (`accessibility_disabled`, `unsupported_distribution`); si no, devuelve `null`.
///
/// **POR QUÉ EXISTE:**
/// Evita duplicar canales `MethodChannel('com.nanoai/share')` entre el compositor
/// multimedia y el coordinador de compartición de tienda/biblioteca (< 70 líneas).
abstract final class WhatsAppRecipientsShare {
  static const _channel = MethodChannel('com.nanoai/share');

  /// Envía texto o archivo multimedia a [recipients] mediante el paquete [package].
  static Future<Map<String, dynamic>?> send({
    required List<String> recipients,
    required String package,
    required String text,
    String? mediaPath,
    bool autoSend = false,
    bool throwOnPlatformError = false,
  }) async {
    try {
      final hasMedia = mediaPath != null && mediaPath.isNotEmpty;
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        hasMedia ? 'sendMediaToRecipients' : 'sendToRecipients',
        {
          'recipients': recipients,
          'package': package,
          if (!hasMedia)
            'text': text
          else ...{
            'path': mediaPath,
            'caption': text,
            if (autoSend) 'autoSend': true,
          },
        },
      );
      return raw;
    } on PlatformException catch (e) {
      if (throwOnPlatformError) {
        throw WhatsAppShareChannelException(e.code, e.message);
      }
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
