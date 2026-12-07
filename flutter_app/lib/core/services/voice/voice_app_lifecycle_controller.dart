import '../../../features/automation/engine/platform/nano_system_api.dart';
import '../../../features/automation/engine/system/installed_app_catalog.dart';
import '../../../features/automation/engine/voice/orchestration/voice_transcript_asr_aliases.dart';
import '../nano_runtime_api.dart';

part 'voice_app_lifecycle_controller_disambiguation.part.dart';

/// QUÉ HACE: resuelve, abre y cierra apps por nombre o alias, sin matar Nano.
/// CÓMO: combina `InstalledAppCatalog` con `AccessibilityService`/Shizuku.
/// POR QUÉ: evita mapas incompletos; "sal de Nano" va a Inicio y conserva la voz.
abstract final class VoiceAppLifecycleController {
  static const String nanoPackage = 'dev.nanoai.mobile';

  static final InstalledAppCatalog _catalog = InstalledAppCatalog(
    MethodChannelSystemInventory(),
  );

  static const Set<String> _nanoAliases = {
    'nano',
    'nano ai',
    'nanoai',
    'nano mobile',
    'buho',
    'búho',
    'asistente nano',
  };

  static const Set<String> _currentAppTokens = {
    '',
    'app',
    'esta app',
    'la app',
    'esta aplicación',
    'la aplicación',
    'esta aplicacion',
    'la aplicacion',
    'actual',
    'ventana',
    'aquí',
    'aqui',
  };

  static const Map<String, String> _fallbackAliases = {
    'whatsapp': 'com.whatsapp',
    'wa': 'com.whatsapp',
    'wpp': 'com.whatsapp',
    'whatsapp business': 'com.whatsapp.w4b',
    'telegram': 'org.telegram.messenger',
    'tg': 'org.telegram.messenger',
    'messenger': 'com.facebook.orca',
    'facebook': 'com.facebook.katana',
    'fb': 'com.facebook.katana',
    'chrome': 'com.android.chrome',
    'youtube': 'com.google.android.youtube',
    'instagram': 'com.instagram.android',
    'tiktok': 'com.zhiliaoapp.musically',
    'spotify': 'com.spotify.music',
    'gmail': 'com.google.android.gm',
    'maps': 'com.google.android.apps.maps',
    'google maps': 'com.google.android.apps.maps',
    'ajustes': 'com.android.settings',
    'settings': 'com.android.settings',
    'configuracion': 'com.android.settings',
    'configuración': 'com.android.settings',
    'camara': 'com.android.camera',
    'cámara': 'com.android.camera',
    'play store': 'com.android.vending',
  };

  /// Devuelve los paquetes candidatos cuando [rawApp] es ambiguo; `[]` si no lo es (V32).
  static Future<List<String>> findAppCandidates(String rawApp) =>
      _findAppCandidatesFor(rawApp);

  /// Resuelve un nombre hablado o paquete a un `packageName` Android real.
  static Future<String?> resolvePackage(String rawApp) async {
    final clean = _cleanTarget(rawApp);
    if (clean.isEmpty) return null;
    final lower = clean.toLowerCase();
    if (_nanoAliases.contains(lower)) return nanoPackage;
    if (RegExp(r'^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z0-9_]+)+$').hasMatch(clean)) {
      return clean;
    }
    try {
      final match = await _catalog.findApp(clean);
      if (match is AppMatchResolved) return match.app.packageName;
    } catch (_) {
      // Fallback al mapa estático si el inventario nativo aún no está listo.
    }
    return _fallbackAliases[lower];
  }

  /// Abre cualquier app instalada (incluido volver a Nano) desde cualquier pantalla.
  static Future<Map<String, dynamic>> openApp(
    String rawApp, {
    bool clearTask = false,
  }) async {
    final clean = _cleanTarget(rawApp);
    if (clean.isEmpty) {
      return {'ok': false, 'message': 'Indica qué aplicación deseas abrir.'};
    }
    final pkg = await resolvePackage(clean);
    if (pkg != null) {
      final ok =
          await NanoRuntimeApi.instance.agentLaunchPackage(pkg, clearTask: clearTask) ||
          await NanoRuntimeApi.instance.launchAndroidPackage(pkg);
      if (ok) {
        return {
          'ok': true,
          'app': clean,
          'packageName': pkg,
          'message': pkg == nanoPackage ? 'Volviendo a Nano.' : 'Abriendo $clean.',
        };
      }
    }
    final fallbackOk =
        await NanoRuntimeApi.instance.agentLaunchPackage(clean, clearTask: clearTask) ||
        await NanoRuntimeApi.instance.launchAndroidPackage(clean);
    return {
      'ok': fallbackOk,
      'app': clean,
      if (pkg != null) 'packageName': pkg,
      'message': fallbackOk
          ? 'Abriendo $clean.'
          : 'No pude abrir "$clean". Verifica que esté instalada.',
    };
  }

  /// Cierra o sale de una app sin matar nunca el proceso activo de Nano.
  static Future<Map<String, dynamic>> closeApp({String? rawApp}) async {
    final clean = _cleanTarget(rawApp ?? '');
    final lower = clean.toLowerCase();
    final isCurrentRequest = _currentAppTokens.contains(lower);

    String? targetPkg = isCurrentRequest ? null : await resolvePackage(clean);
    if (isCurrentRequest) {
      final snap = await NanoRuntimeApi.instance.agentDumpSnapshot();
      targetPkg = snap?['package']?.toString().trim();
    }

    // Protección crítica: salir de Nano va a Inicio para conservar la sesión de voz.
    if (targetPkg == nanoPackage || _nanoAliases.contains(lower)) {
      final ok = await NanoRuntimeApi.instance.agentGlobalAction('home');
      return {
        'ok': ok,
        'mode': 'home',
        'packageName': nanoPackage,
        'message': ok
            ? 'Salí de Nano a la pantalla de inicio.'
            : 'No pude salir de Nano. Revisa el servicio de Accesibilidad.',
      };
    }

    // Si Shizuku está activo y autorizado, realiza cierre real de la app objetivo.
    if (targetPkg != null && targetPkg.isNotEmpty) {
      final shizuku = await NanoRuntimeApi.instance.queryShizukuStatus();
      final canForceStop =
          shizuku['installed'] == true &&
          shizuku['binderAlive'] == true &&
          shizuku['permissionGranted'] == true;
      if (canForceStop) {
        final stopped = await NanoRuntimeApi.instance.shizukuForceStop(targetPkg);
        if (stopped) {
          final label = clean.isEmpty ? targetPkg : clean;
          return {
            'ok': true,
            'mode': 'force_stop',
            'packageName': targetPkg,
            'message': 'Cerré $label por completo.',
          };
        }
      }
    }

    // Fallback seguro sin Shizuku: salir limpiamente a la pantalla de inicio.
    final wentHome = await NanoRuntimeApi.instance.agentGlobalAction('home');
    final label = clean.isEmpty ? 'la app actual' : clean;
    return {
      'ok': wentHome,
      'mode': 'home_fallback',
      if (targetPkg != null && targetPkg.isNotEmpty) 'packageName': targetPkg,
      'message': wentHome
          ? 'Salí de $label a Inicio (activa Shizuku para cierre forzado total).'
          : 'No pude cerrar $label. Activa Accesibilidad de Nano.',
    };
  }

  /// Limpia artículos, puntuación y variantes fonéticas STT ("a guasap." -> "WhatsApp").
  static String _cleanTarget(String raw) {
    var out = raw.trim().replaceAll(RegExp(r'[.!?¡¿]+$'), '').trim();
    out = out.replaceFirst(
      RegExp(
        r'^(?:la\s+app\s+(?:de\s+)?|la\s+aplicaci[oó]n\s+(?:de\s+)?|app\s+(?:de\s+)?|de\s+|a\s+|en\s+)',
        caseSensitive: false,
      ),
      '',
    );
    return VoiceTranscriptAsrAliases.normalize(out);
  }
}
