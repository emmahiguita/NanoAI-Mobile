// nano_youtube_voice_helpers.part.dart — Helpers asíncronos de reproducción YouTube para voz.
// QUÉ HACE: Encapsula la espera de controlador, apertura por índice `#result:N`, arranque de
//   reproducción y evaluación segura de scripts DOM de YouTube.
// CÓMO FUNCIONA: Extiende [NanoYouTubeVoiceBridge] acotando reintentos y decodificando JSON.
// POR QUÉ EXISTE: Mantiene `nano_youtube_voice_bridge.dart` bajo el límite de 199 líneas (SRP).

part of 'nano_youtube_voice_bridge.dart';

extension _NanoYouTubeVoiceHelpers on NanoYouTubeVoiceBridge {
  int? _parseResultIndex(String query) {
    final m = RegExp(r'^#result:(\d+)$').firstMatch(query);
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  Future<bool> _openResultAt(InAppWebViewController ctrl, int indexOneBased) async {
    final script = NanoYouTubeDomScripts.clickResultAt(indexOneBased);
    for (var i = 0; i < 18; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      final res = await _evalPlayer(ctrl, script);
      final st = res['state'];
      if (st == 'on_watch' || st == 'clicked') return true;
      if (st == 'out_of_range') return false;
    }
    return false;
  }

  Future<Map<String, dynamic>> _waitAndPlayVideo(InAppWebViewController ctrl) async {
    for (var i = 0; i < 16; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      final res = await _evalPlayer(ctrl, NanoYouTubeDomScripts.playVideoScript);
      if (res['state'] == 'playing') return res;
      if (res['state'] == 'play_requested') {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        return _evalPlayer(ctrl, NanoYouTubeDomScripts.checkPlayingScript);
      }
    }
    return const {'state': 'no_video'};
  }

  Future<InAppWebViewController?> _waitForController() async {
    var ctrl = _controllerReader?.call();
    if (ctrl != null) return ctrl;
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 220));
      ctrl = _controllerReader?.call();
      if (ctrl != null) return ctrl;
    }
    return null;
  }

  Future<Map<String, dynamic>> _evalPlayer(
    InAppWebViewController ctrl,
    String script,
  ) async {
    try {
      final raw = await ctrl.evaluateJavascript(source: script);
      if (raw is String && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
      }
      if (raw is Map) return Map<String, dynamic>.from(raw);
    } catch (_) {}
    return const {'state': 'error'};
  }
}
