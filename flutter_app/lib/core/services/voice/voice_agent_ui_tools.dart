import '../nano_runtime_api.dart';

/// Herramientas de automatización UI universal (fuera y dentro de Nano).
abstract final class VoiceAgentUiTools {
  static const _appAliases = <String, String>{
    'whatsapp': 'com.whatsapp',
    'wa': 'com.whatsapp',
    'whatsapp business': 'com.whatsapp.w4b',
    'chrome': 'com.android.chrome',
    'youtube': 'com.google.android.youtube',
    'instagram': 'com.instagram.android',
    'tiktok': 'com.zhiliaoapp.musically',
    'spotify': 'com.spotify.music',
    'ajustes': 'com.android.settings',
    'settings': 'com.android.settings',
    'configuracion': 'com.android.settings',
    'configuración': 'com.android.settings',
    'camara': 'com.android.camera',
    'cámara': 'com.android.camera',
  };

  static List<Map<String, dynamic>> get declarations => [
    {
      'name': 'tap_element',
      'description': 'Toca un botón o elemento visible en pantalla por su texto.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'text': {'type': 'STRING', 'description': 'Texto exacto o visible del elemento'},
        },
        'required': ['text'],
      },
    },
    {
      'name': 'tap_at',
      'description': 'Toca unas coordenadas (x, y) en la pantalla actual.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'x': {'type': 'INTEGER'},
          'y': {'type': 'INTEGER'},
        },
        'required': ['x', 'y'],
      },
    },
    {
      'name': 'type_text',
      'description': 'Escribe texto en el campo enfocado de la app actual y opcionalmente pulsa Enter/Enviar.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'text': {'type': 'STRING'},
          'submit': {'type': 'BOOLEAN'},
        },
        'required': ['text'],
      },
    },
    {
      'name': 'swipe_screen',
      'description': 'Desliza la pantalla actual en una dirección (up, down, left, right).',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'direction': {'type': 'STRING'},
        },
        'required': ['direction'],
      },
    },
    {
      'name': 'close_current_app',
      'description': 'Cierra la aplicación actual en primer plano usando recientes o vuelve al inicio.',
      'parameters': {'type': 'OBJECT', 'properties': {}},
    },
  ];

  static Future<bool> launchSmartApp(String rawApp) async {
    final clean = rawApp.trim();
    if (clean.isEmpty) return false;
    final pkg = _appAliases[clean.toLowerCase()];
    if (pkg != null) {
      if (await NanoRuntimeApi.instance.agentLaunchPackage(pkg)) return true;
      if (await NanoRuntimeApi.instance.launchApp(pkg)) return true;
    }
    if (await NanoRuntimeApi.instance.launchApp(clean)) return true;
    return NanoRuntimeApi.instance.agentLaunchPackage(clean);
  }

  static Future<Map<String, dynamic>?> tryExecute(
    String name,
    Map<String, dynamic> args,
  ) async {
    switch (name) {
      case 'tap_element':
        final text = (args['text'] ?? '').toString().trim();
        // ignore: deprecated_member_use_from_same_package
        final ok = await NanoRuntimeApi.instance.agentTapOnText(text);
        return {'ok': ok, 'text': text};
      case 'tap_at':
        final x = (args['x'] as num?)?.toInt() ?? 0;
        final y = (args['y'] as num?)?.toInt() ?? 0;
        final ok = await NanoRuntimeApi.instance.agentTapAt(x, y);
        return {'ok': ok, 'x': x, 'y': y};
      case 'type_text':
        final text = (args['text'] ?? '').toString();
        final submit = args['submit'] == true;
        final ok = await NanoRuntimeApi.instance.agentInputText(text);
        if (ok && submit) {
          await NanoRuntimeApi.instance.agentSubmitFocusedInput();
        }
        return {'ok': ok, 'text': text, 'submitted': submit};
      case 'swipe_screen':
        return _swipe((args['direction'] ?? 'up').toString().toLowerCase());
      case 'close_current_app':
        final recents = await NanoRuntimeApi.instance.agentGlobalAction('recents');
        await Future<void>.delayed(const Duration(milliseconds: 350));
        final swiped = await NanoRuntimeApi.instance.agentSwipe(
          540,
          1400,
          540,
          300,
          durationMs: 220,
        );
        return {'ok': recents && swiped};
      default:
        return null;
    }
  }

  static Future<Map<String, dynamic>> _swipe(String direction) async {
    final (x1, y1, x2, y2) = switch (direction) {
      'down' => (540, 500, 540, 1600),
      'left' => (900, 1100, 150, 1100),
      'right' => (150, 1100, 900, 1100),
      _ => (540, 1600, 540, 500),
    };
    final ok = await NanoRuntimeApi.instance.agentSwipe(
      x1,
      y1,
      x2,
      y2,
      durationMs: 280,
    );
    return {'ok': ok, 'direction': direction};
  }
}
