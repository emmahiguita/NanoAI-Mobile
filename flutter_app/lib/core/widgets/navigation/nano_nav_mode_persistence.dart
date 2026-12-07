// nano_nav_mode_persistence.dart — Persistencia ligera del modo y lado de navegación.
//
// QUÉ HACE:
// Guarda y restaura en `SharedPreferences` si el usuario prefiere Barra Inferior o Drawer,
// así como el lado elegido (izquierdo o derecho) del acceso lateral.
//
// CÓMO FUNCIONA:
// Opera de forma asíncrona con tolerancia a fallos (`try/catch`) para no bloquear el
// arranque ni fallar en entornos donde el plugin de preferencias no esté disponible.
//
// POR QUÉ EXISTE:
// Separa el almacenamiento (SRP) de `NanoNavModeNotifier` para mantener cada archivo < 200 líneas
// y conservar las preferencias visuales del usuario entre reinicios de la app.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// Preferencias persistidas de presentación de la navegación principal.
class NanoNavModePreferences {
  const NanoNavModePreferences({
    required this.isDrawerMode,
    required this.drawerOnRight,
  });

  final bool isDrawerMode;
  final bool drawerOnRight;
}

/// Repositorio ligero sobre `SharedPreferences` para modo Dock/Drawer y lado lateral.
class NanoNavModePersistence {
  const NanoNavModePersistence._();

  static const _kDrawerModeKey = 'nano_nav_presentation_drawer_mode';
  static const _kDrawerOnRightKey = 'nano_nav_presentation_drawer_on_right';

  /// Lee las preferencias guardadas; devuelve `null` si nunca se guardaron o si no hay plugin.
  static Future<NanoNavModePreferences?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!prefs.containsKey(_kDrawerModeKey) &&
          !prefs.containsKey(_kDrawerOnRightKey)) {
        return null;
      }
      return NanoNavModePreferences(
        isDrawerMode: prefs.getBool(_kDrawerModeKey) ?? false,
        drawerOnRight: prefs.getBool(_kDrawerOnRightKey) ?? false,
      );
    } catch (_) {
      return null;
    }
  }

  /// Persiste la elección actual de modo y lado sin interrumpir la interacción táctil.
  static Future<void> save({
    required bool isDrawerMode,
    required bool drawerOnRight,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kDrawerModeKey, isDrawerMode);
      await prefs.setBool(_kDrawerOnRightKey, drawerOnRight);
    } catch (_) {}
  }
}
