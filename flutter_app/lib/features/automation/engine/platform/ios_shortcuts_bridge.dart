// ios_shortcuts_bridge.dart — Puente hacia Atajos de Apple (shortcuts://) en iOS.
//
// QUÉ HACE:
// Permite disparar un Atajo de iOS configurado por el usuario para enviar mensajes
// por WhatsApp instalado sin pulsar Enviar manualmente o ejecutar acciones del sistema.
//
// CÓMO FUNCIONA:
// - Persiste en SharedPreferences el nombre del Atajo (por defecto `NanoWhatsApp`).
// - Invoca el método nativo `runShortcut` sobre `com.nanoai/share`, pasando el
//   payload JSON (`{"recipient":..., "message":...}`) o texto directo al Atajo.
//
// POR QUÉ:
// Ofrece un canal nativo iOS sin AccessibilityService manteniendo < 80 líneas.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class IosShortcutsBridge {
  const IosShortcutsBridge();

  static const _channel = MethodChannel('com.nanoai/share');
  static const _prefKey = 'nano_ios_whatsapp_shortcut_name';
  static const String defaultWhatsAppShortcut = 'NanoWhatsApp';

  Future<String> getWhatsAppShortcutName() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey)?.trim() ?? '';
    return saved.isEmpty ? defaultWhatsAppShortcut : saved;
  }

  Future<void> setWhatsAppShortcutName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final clean = name.trim();
    await prefs.setString(
      _prefKey,
      clean.isEmpty ? defaultWhatsAppShortcut : clean,
    );
  }

  /// Ejecuta cualquier Atajo de iOS por nombre con entrada textual opcional.
  Future<bool> runShortcut({required String name, String input = ''}) async {
    if (!Platform.isIOS) return false;
    final cleanName = name.trim();
    if (cleanName.isEmpty) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('runShortcut', {
        'name': cleanName,
        'input': input,
      });
      return ok == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Invoca el Atajo de WhatsApp con destinatario y mensaje en formato JSON.
  Future<bool> sendWhatsAppViaShortcut({
    required String recipient,
    required String message,
  }) async {
    final name = await getWhatsAppShortcutName();
    final payload = jsonEncode({
      'recipient': recipient.trim(),
      'message': message.trim(),
    });
    return runShortcut(name: name, input: payload);
  }
}
