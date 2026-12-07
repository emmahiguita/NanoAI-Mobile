/// Métodos auxiliares de vinculación, captura y recarga para WhatsApp Web.
///
/// QUÉ HACE:
/// Ejecuta acciones puntuales sobre `InAppWebViewController`: cambio a código telefónico,
/// captura de pantalla del QR, extracción del código de 8 dígitos y registro del handler JS.
///
/// CÓMO FUNCIONA:
/// Reemplaza de forma idempotente el handler `WhatsAppWebEvent` y despacha los eventos
/// `status_changed` y `conversations_changed` hacia callbacks validados del controlador.
///
/// POR QUÉ EXISTE:
/// Aísla la interacción directa con handlers JS bajo SRP manteniendo archivos < 199 líneas.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../domain/whatsapp_media_payload.dart';
import 'whatsapp_web_js_bridge.dart';
import 'whatsapp_web_session_decoder.dart';

abstract final class WhatsAppWebBridgeActions {
  /// Registra el receptor idempotente de eventos del DOM de WhatsApp Web.
  static void registerJsHandlers(
    InAppWebViewController controller, {
    required void Function(WhatsAppWebSessionInfo) onSessionChanged,
    required bool Function() isFeedEnabled,
    required void Function(Object? conversations, String account) onConversations,
  }) {
    controller.removeJavaScriptHandler(handlerName: 'WhatsAppWebEvent');
    controller.addJavaScriptHandler(
      handlerName: 'WhatsAppWebEvent',
      callback: (args) {
        if (args.isEmpty || args.first is! Map) return {'accepted': false};
        final map = Map<String, dynamic>.from(args.first as Map);
        final event = map['event'] as String?;
        final data = map['data'] is Map
            ? Map<String, dynamic>.from(map['data'] as Map)
            : <String, dynamic>{};
        if (event == 'status_changed') {
          onSessionChanged(decodeWhatsAppWebSession(data));
        } else if (event == 'conversations_changed') {
          if (!isFeedEnabled() || data['conversations'] is! List) {
            return {'accepted': false};
          }
          final account = '${data['account'] ?? ''}';
          if (account.isEmpty) return {'accepted': false};
          onConversations(data['conversations'], account);
          return {'accepted': true};
        }
        return {'accepted': false};
      },
    );
  }

  static Future<bool> switchToPhoneLinking(
    InAppWebViewController? controller,
  ) async {
    if (controller == null) return false;
    final result = await controller.evaluateJavascript(
      source: WhatsAppWebJsBridge.switchToPhoneCodeScript,
    );
    return result == true;
  }

  static Future<Uint8List?> captureScreen(
    InAppWebViewController? controller,
  ) async {
    if (controller == null) return null;
    try {
      return await controller.takeScreenshot();
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getPairingCode(
    InAppWebViewController? controller,
  ) async {
    if (controller == null) return null;
    final res = await controller.evaluateJavascript(
      source: WhatsAppWebJsBridge.extractPairingCodeScript,
    );
    return res?.toString();
  }

  static Future<void> reloadSession(
    InAppWebViewController? controller,
  ) async {
    await controller?.reload();
  }
}
