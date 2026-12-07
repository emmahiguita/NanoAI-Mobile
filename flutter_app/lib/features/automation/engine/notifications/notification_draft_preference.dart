import 'package:shared_preferences/shared_preferences.dart';

/// QUÉ HACE: Persiste el interruptor «Borradores IA en notificaciones».
/// CÓMO FUNCIONA: Guarda un booleano en `FlutterSharedPreferences` (clave
/// nativa `flutter.automation.notification_drafts_enabled`), la misma que lee
/// `NanoOwnNotificationChannels.isDraftNotificationsEnabled` en Kotlin.
/// POR QUÉ EXISTE: Una sola fuente de verdad compartida por la UI, el engine
/// headless y el presentador nativo; apagado por defecto (opt-in explícito).
abstract final class NotificationDraftPreference {
  static const _key = 'automation.notification_drafts_enabled';

  /// Relee disco antes de consultar: el engine headless y el de UI tienen
  /// cachés separadas y el usuario puede cambiar el valor en cualquiera.
  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs.getBool(_key) ?? false;
  }

  /// Activa o desactiva la redacción automática de borradores al recibir mensajes.
  static Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, enabled);
  }
}
