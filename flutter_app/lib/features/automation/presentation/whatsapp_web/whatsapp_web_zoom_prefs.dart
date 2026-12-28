// whatsapp_web_zoom_prefs.dart — Persistencia y límites seguros del zoom en WhatsApp Web.
//
// QUÉ HACE: Guarda y recupera la escala de zoom elegida por el usuario en móvil/tablet.
// CÓMO FUNCIONA: Persiste un double acotado en `[minScale, maxScale]` usando SharedPreferences.
// POR QUÉ EXISTE: Aplica SRP para no mezclar persistencia con la vista de WhatsApp Web (< 200 líneas).

library;

import 'package:shared_preferences/shared_preferences.dart';

abstract final class WhatsAppWebZoomPrefs {
  static const String _key = 'wa_web_mobile_zoom_v1';
  static const double minScale = 0.65;
  static const double maxScale = 1.50;
  static const double defaultScale = 1.0;
  static const double step = 0.10;

  /// Carga la escala guardada o devuelve [defaultScale] (1.0) si no existe.
  static Future<double> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getDouble(_key);
      if (saved == null || saved.isNaN) return defaultScale;
      return saved.clamp(minScale, maxScale);
    } catch (_) {
      return defaultScale;
    }
  }

  /// Guarda la escala normalizada para conservarla entre recargas y reaperturas.
  static Future<void> save(double scale) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_key, scale.clamp(minScale, maxScale));
    } catch (_) {}
  }

  static double stepUp(double current) =>
      ((current + step) * 100).roundToDouble() / 100.0 > maxScale
      ? maxScale
      : ((current + step) * 100).roundToDouble() / 100.0;

  static double stepDown(double current) =>
      ((current - step) * 100).roundToDouble() / 100.0 < minScale
      ? minScale
      : ((current - step) * 100).roundToDouble() / 100.0;
}
