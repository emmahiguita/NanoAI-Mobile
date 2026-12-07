import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../features/automation/engine/platform/whatsapp_media_share.dart';
import '../nano_runtime_api.dart';
import 'voice_agent_system_declarations.dart';
import 'voice_system_bridge.dart';

/// Herramientas universales de sistema, multimedia, visión en vivo y compartir para voz.
///
/// QUÉ HACE: expone y ejecuta `toggle_screen_vision`, `media_control`, `volume_control`,
/// `toggle_flashlight`, `get_battery_status`, `set_timer`, `set_alarm`, `clipboard_action`,
/// `dial_phone` y `capture_screen_and_share`.
/// CÓMO FUNCIONA: delega acciones nativas en [VoiceSystemBridge] y conecta la visión en
/// vivo con la sesión activa mediante el callback [onToggleScreenVision].
/// POR QUÉ EXISTE: amplía las capacidades universales del agente sin inflar `voice_agent_tools.dart`.
abstract final class VoiceAgentSystemTools {
  /// Callback conectado por `LiveVoiceSession` activa para encender/apagar visión en vivo.
  static Future<bool> Function(bool enabled)? onToggleScreenVision;

  static List<Map<String, dynamic>> get declarations =>
      voiceAgentSystemToolDeclarations;

  static Future<Map<String, dynamic>?> tryExecute(
    String name,
    Map<String, dynamic> args,
  ) async {
    String str(String key) => (args[key] ?? '').toString().trim();
    switch (name) {
      case 'toggle_screen_vision':
        final enabled = args['enabled'] == true;
        final handler = onToggleScreenVision;
        if (handler == null) {
          return {'ok': false, 'message': 'La visión en vivo solo está disponible en sesión Live.'};
        }
        final ok = await handler(enabled);
        return {
          'ok': ok,
          'enabled': enabled,
          'message': ok
              ? (enabled ? 'Visión de pantalla en tiempo real activada.' : 'Visión de pantalla desactivada.')
              : 'No se pudo cambiar la visión de pantalla.',
        };
      case 'media_control':
        final action = str('action');
        return {'ok': await VoiceSystemBridge.mediaControl(action), 'action': action};
      case 'volume_control':
        return VoiceSystemBridge.volumeControl(str('action'), stream: str('stream'));
      case 'toggle_flashlight':
        final enabled = args['enabled'] == true;
        return {'ok': await VoiceSystemBridge.setTorch(enabled), 'enabled': enabled};
      case 'get_battery_status':
        return VoiceSystemBridge.getBatteryStatus();
      case 'set_timer':
        final secs = (args['seconds'] as num?)?.toInt() ?? 0;
        final ok = await VoiceSystemBridge.setTimer(secs, label: str('label'));
        return {'ok': ok, 'seconds': secs};
      case 'set_alarm':
        final hour = (args['hour'] as num?)?.toInt() ?? -1;
        final minute = (args['minute'] as num?)?.toInt() ?? -1;
        final ok = await VoiceSystemBridge.setAlarm(hour, minute, label: str('label'));
        return {'ok': ok, 'hour': hour, 'minute': minute};
      case 'clipboard_action':
        return _clipboardAction(str('action'), str('text'));
      case 'dial_phone':
        final phone = str('phone');
        return {'ok': await VoiceSystemBridge.dialNumber(phone), 'phone': phone};
      case 'capture_screen_and_share':
        return captureAndShare(contact: str('contact'), caption: str('caption'));
      default:
        return null;
    }
  }

  static Future<Map<String, dynamic>> _clipboardAction(String action, String text) async {
    if (action.toLowerCase() == 'copy') {
      await Clipboard.setData(ClipboardData(text: text));
      return {'ok': true, 'action': 'copy', 'length': text.length};
    }
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return {'ok': true, 'action': 'read', 'text': data?.text ?? ''};
  }

  /// Captura pantalla vía AccessibilityService y la comparte por WhatsApp o selector del sistema.
  static Future<Map<String, dynamic>> captureAndShare({
    required String contact,
    required String caption,
  }) async {
    final snap = await NanoRuntimeApi.instance.agentDumpAtomicSnapshot(includeScreenshot: true);
    final raw = snap?['screenshotPng'] ?? snap?['screenshot'] ?? snap?['screenshotBase64'];
    final bytes = raw is Uint8List
        ? raw
        : (raw is String && raw.isNotEmpty ? base64Decode(raw) : null);
    if (bytes == null || bytes.isEmpty) {
      return {'ok': false, 'error': 'No se pudo capturar la pantalla. Activa Accesibilidad de Nano.'};
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}nano_cap_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(bytes, flush: true);
    if (contact.isNotEmpty) {
      final ok = await const WhatsAppMediaShare().shareFile(path: file.path, contact: contact, caption: caption);
      return {'ok': ok, 'path': file.path, 'contact': contact};
    }
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], text: caption.isEmpty ? null : caption));
    return {'ok': true, 'path': file.path};
  }
}
