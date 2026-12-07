import '../../../features/automation/engine/voice/orchestration/voice_ui_input_keywords.dart';
import '../../../features/automation/engine/voice/orchestration/voice_whatsapp_ui_fallback.dart';
import '../nano_runtime_api.dart';
import 'voice_agent_ui_declarations.dart';
import 'voice_app_lifecycle_controller.dart';

/// Herramientas de automatización UI universal (dentro y fuera de Nano).
///
/// QUÉ HACE: expone acciones de interacción en pantalla (tap, escritura, borrado,
/// botón atrás, pulsar Enviar, scroll) y ciclo de vida de apps (`open_app`, `close_app`, `close_current_app`).
/// CÓMO FUNCIONA: delega apertura/cierre al catálogo real en
/// [VoiceAppLifecycleController] y el botón Enviar activo en [VoiceWhatsAppUiFallback].
/// POR QUÉ EXISTE: permite navegar y auditar cualquier app por voz o script (< 140 líneas).
abstract final class VoiceAgentUiTools {
  static List<Map<String, dynamic>> get declarations =>
      voiceAgentUiToolDeclarations;

  /// Abre cualquier app instalada (incluido Nano, WhatsApp y Telegram).
  static Future<bool> launchSmartApp(String rawApp) async {
    final result = await VoiceAppLifecycleController.openApp(rawApp);
    return result['ok'] == true;
  }

  static Future<Map<String, dynamic>?> tryExecute(
    String name,
    Map<String, dynamic> args,
  ) async {
    switch (name) {
      case 'press_send':
        final ok = await VoiceWhatsAppUiFallback.sendInActiveChat();
        return {'ok': ok, 'action': 'press_send'};
      case 'tap_element':
        final text = (args['text'] ?? '').toString().trim();
        if (VoiceUiInputKeywords.sendLabels.contains(text.toLowerCase())) {
          final ok = await VoiceWhatsAppUiFallback.sendInActiveChat();
          return {'ok': ok, 'text': text, 'via': 'sendInActiveChat'};
        }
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
      case 'clear_text':
        final ok = await NanoRuntimeApi.instance.agentInputText('');
        return {'ok': ok, 'action': 'clear_text'};
      case 'press_back':
        final ok = await NanoRuntimeApi.instance.agentGlobalAction('back');
        return {'ok': ok, 'action': 'press_back'};
      case 'swipe_screen':
        return _swipe((args['direction'] ?? 'up').toString().toLowerCase());
      case 'close_app':
        final app = (args['app'] ?? '').toString().trim();
        return VoiceAppLifecycleController.closeApp(
          rawApp: app.isEmpty ? null : app,
        );
      case 'close_current_app':
        return VoiceAppLifecycleController.closeApp();
      default:
        return null;
    }
  }

  /// Calcula el deslizamiento proporcional a los bounds reales de la pantalla.
  static Future<Map<String, dynamic>> _swipe(String direction) async {
    var sw = 1080;
    var sh = 2400;
    final snap = await NanoRuntimeApi.instance.agentDumpSnapshot();
    final nodes = snap?['nodes'];
    if (nodes is List) {
      var maxX = 0;
      var maxY = 0;
      for (final node in nodes) {
        final bounds = node is Map ? node['bounds'] : null;
        if (bounds is List && bounds.length >= 4) {
          final r = (bounds[2] as num?)?.toInt() ?? 0;
          final b = (bounds[3] as num?)?.toInt() ?? 0;
          if (r > maxX) maxX = r;
          if (b > maxY) maxY = b;
        }
      }
      if (maxX > 200 && maxY > 300) {
        sw = maxX;
        sh = maxY;
      }
    }
    final cx = sw ~/ 2;
    final cy = sh ~/ 2;
    final (x1, y1, x2, y2) = switch (direction) {
      'down' => (cx, (sh * 0.25).round(), cx, (sh * 0.75).round()),
      'left' => ((sw * 0.82).round(), cy, (sw * 0.18).round(), cy),
      'right' => ((sw * 0.18).round(), cy, (sw * 0.82).round(), cy),
      _ => (cx, (sh * 0.75).round(), cx, (sh * 0.25).round()),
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
