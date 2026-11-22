import 'dart:io';

/// QUÉ HACE:
/// Utilidades centrales de endurecimiento, sanitización e integridad del entorno.
///
/// CÓMO FUNCIONA:
/// 1. Sanitiza inputs y redacta rutas internas de la app y secretos de sesión.
/// 2. Bloquea bytes nulos para prevenir ataques de truncamiento C-string.
/// 3. Realiza verificaciones pasivas de integridad del sistema operativo
///    (OWASP MASVS-RESILIENCE) detectando binarios de superusuario (su).
///
/// POR QUÉ:
/// Protege la confidencialidad de datos en logs y previene abusos de comandos
/// en entornos potencialmente comprometidos (< 100 líneas).
class SecurityUtils {
  static const List<String> _suPaths = [
    '/system/app/Superuser.apk',
    '/sbin/su',
    '/system/bin/su',
    '/system/xbin/su',
    '/data/local/xbin/su',
    '/data/local/bin/su',
    '/system/sd/xbin/su',
    '/system/bin/failsafe/su',
    '/data/local/su',
  ];

  /// Comprueba de forma no intrusiva si el dispositivo presenta rastros de root.
  static bool isDeviceRooted() {
    if (!Platform.isAndroid) return false;
    try {
      for (final path in _suPaths) {
        if (File(path).existsSync()) return true;
      }
    } catch (_) {}
    return false;
  }

  /// Sanitiza una cadena de texto para prevenir inyección y loggear información sensible.
  static String sanitizeInput(String value) {
    var s = value;

    // Redactar paths de sistema
    s = s.replaceAll(RegExp(r'/data/(user|data)/0/[^\s]+'), '<app-data>');
    s = s.replaceAll(
      RegExp(r'C:\\Users\\[^\s]+', caseSensitive: false),
      '<user-path>',
    );

    // Redactar secrets
    s = s.replaceAll(
      RegExp(
        r'(token|password|passwd|secret|key)=([^\s&]+)',
        caseSensitive: false,
      ),
      r'$1=<redacted>',
    );

    // Redactar números telefónicos completos para privacidad en logs
    s = s.replaceAllMapped(
      RegExp(r'(\+?\d{2,4})(\d{4,})(\d{3})'),
      (m) => '${m[1]}****${m[3]}',
    );

    // Truncar strings largos
    if (s.length > 500) s = '${s.substring(0, 500)}...';

    return s;
  }

  /// Sanitiza un comando para prevenir inyección de caracteres nulos y desbordamientos.
  static String sanitizeCommand(String cmd) {
    // Bloquear bytes nulos para prevenir ataques de truncamiento C-string
    if (cmd.contains('\x00')) {
      throw ArgumentError('Comando contiene byte nulo no permitido');
    }

    // Validar longitud máxima para prevenir desbordamientos
    if (cmd.length > 65536) {
      throw ArgumentError('Comando demasiado largo (máximo 65536 caracteres)');
    }

    return cmd;
  }

  /// Detecta si un comando intenta eliminar directorios de datos críticos de Nano.
  static bool isDangerousAppCommand(String cmd) {
    final lower = cmd.toLowerCase();
    if (lower.contains('rm ') &&
        (lower.contains('dev.nanoai.mobile') ||
            lower.contains('databases') ||
            lower.contains('shared_prefs'))) {
      return true;
    }
    return false;
  }
}
