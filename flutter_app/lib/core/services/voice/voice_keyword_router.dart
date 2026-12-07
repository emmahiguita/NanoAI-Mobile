import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'voice_agent_tools.dart';
import 'voice_ui_action_approval_gate.dart';

/// Enrutador rápido y determinista de keywords cortas para el agente de voz.
///
/// QUÉ HACE: intercepta comandos breves y fáciles (ej. "inicio", "atrás", "baja",
/// "mira mi pantalla", "deja de ver", "pausa", "siguiente", "sube volumen", "linterna")
/// con soporte opcional para el prefijo "oye nano" / "nano".
/// CÓMO FUNCIONA: normaliza acentos y signos de puntuación, aplica deduplicación temporal
/// (`cooldown`) para evitar disparos dobles en transcripciones parciales de Gemini Live,
/// y despacha directamente a [VoiceAgentTools.execute] sin esperar un roundtrip extra.
/// POR QUÉ EXISTE: hace que los comandos de 1–3 palabras respondan casi al instante y de
/// forma predecible en cualquier aplicación abierta.
class VoiceKeywordRouter {
  VoiceKeywordRouter({
    this.cooldown = const Duration(milliseconds: 1800),
    this.requireWakeWord = false,
  });

  final Duration cooldown;
  bool requireWakeWord;

  String _lastKey = '';
  DateTime _lastTriggeredAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Evalúa una transcripción de usuario; devuelve `true` si disparó una keyword.
  Future<bool> tryHandle(String rawTranscript) async {
    var clean = _normalize(rawTranscript);
    if (clean.isEmpty) return false;

    // V12: una frase afirmativa consume la aprobación pendiente y ejecuta directo.
    final approved = VoiceUiActionApprovalGate.consumeApproval(clean);
    if (approved != null) {
      final res = await VoiceUiActionApprovalGate.executeApproved(
        approved.$1,
        approved.$2,
      );
      return res?['ok'] == true;
    }

    final hadWakeWord = _wakePrefix.hasMatch(clean);
    if (hadWakeWord) {
      clean = clean.replaceFirst(_wakePrefix, '').trim();
    } else if (requireWakeWord) {
      return false;
    }
    if (clean.isEmpty) return false;

    final match = _matchKeyword(clean);
    if (match == null) return false;

    final now = DateTime.now();
    if (_lastKey == match.key && now.difference(_lastTriggeredAt) < cooldown) {
      return false;
    }
    _lastKey = match.key;
    _lastTriggeredAt = now;

    debugPrint('[voice_keyword] "${match.key}" -> ${match.tool}(${match.args})');
    if (match.key.startsWith('vision_')) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    await VoiceAgentTools.execute(match.tool, match.args);
    _recordFired(match.tool, match.args);
    return true;
  }

  void reset() {
    _lastKey = '';
    _lastTriggeredAt = DateTime.fromMillisecondsSinceEpoch(0);
    _firedRegistry.clear();
  }

  // V10: registro temporal de keywords disparadas; evita la doble ejecución cuando
  // Gemini Live devuelve además un toolCall equivalente del mismo turno.
  static final Map<String, DateTime> _firedRegistry = <String, DateTime>{};
  static const Duration _suppressWindow = Duration(seconds: 4);

  static void _recordFired(String tool, Map<String, dynamic> args) {
    _firedRegistry[_signature(tool, args)] = DateTime.now();
    if (_firedRegistry.length > 40) {
      final cutoff = DateTime.now().subtract(_suppressWindow);
      _firedRegistry.removeWhere((_, t) => t.isBefore(cutoff));
    }
  }

  /// Devuelve `true` si una keyword equivalente se disparó hace menos de 4s.
  static bool suppressToolCall(String tool, Map<String, dynamic> args) {
    final fired = _firedRegistry[_signature(tool, args)];
    if (fired == null) return false;
    if (DateTime.now().difference(fired) > _suppressWindow) {
      _firedRegistry.remove(_signature(tool, args));
      return false;
    }
    return true;
  }

  static String _signature(String tool, Map<String, dynamic> args) {
    final keys = args.keys.toList()..sort();
    return '$tool|${keys.map((k) => '$k=${args[k]}').join('|')}';
  }

  static final RegExp _wakePrefix = RegExp(
    r'^(?:oye|hey|ok|hola)\s+nano\b[\s,.:-]*|^nano\b[\s,.:-]*',
  );

  static _KeywordAction? _matchKeyword(String text) {
    // ── Visión de pantalla en tiempo real ──────────────────────────────────
    if (_inSet(text, const {
      'mira mi pantalla',
      've mi pantalla',
      'ver pantalla',
      'ver mi pantalla',
      'activa vision',
      'enciende vision',
      'mira pantalla',
    })) {
      return const _KeywordAction('vision_on', 'toggle_screen_vision', {'enabled': true});
    }
    if (_inSet(text, const {
      'deja de ver',
      'deja de mirar',
      'apaga vision',
      'desactiva vision',
      'no mires',
    })) {
      return const _KeywordAction('vision_off', 'toggle_screen_vision', {'enabled': false});
    }

    // ── Navegación global y scroll ─────────────────────────────────────────
    if (_inSet(text, const {'inicio', 've a inicio', 'pantalla de inicio', 'home'})) {
      return const _KeywordAction('home', 'device_action', {'action': 'home'});
    }
    if (_inSet(text, const {'atras', 'regresa', 'devuelvete'})) {
      return const _KeywordAction('back', 'device_action', {'action': 'back'});
    }
    if (_inSet(text, const {'recientes', 'apps recientes'})) {
      return const _KeywordAction('recents', 'device_action', {'action': 'recents'});
    }
    if (_inSet(text, const {'notificaciones', 'abre notificaciones'})) {
      return const _KeywordAction('notifications', 'device_action', {'action': 'notifications'});
    }
    if (_inSet(text, const {'baja', 'desliza abajo', 'scroll abajo'})) {
      return const _KeywordAction('swipe_up', 'swipe_screen', {'direction': 'up'});
    }
    if (_inSet(text, const {'sube', 'desliza arriba', 'scroll arriba'})) {
      return const _KeywordAction('swipe_down', 'swipe_screen', {'direction': 'down'});
    }
    if (_inSet(text, const {'vuelve a nano', 'regresa a nano', 'abre nano'})) {
      return const _KeywordAction('return_nano', 'return_to_nano', {});
    }
    if (_inSet(text, const {'cierra app', 'cierra esta app', 'sal de aqui'})) {
      return const _KeywordAction('close_app', 'close_current_app', {});
    }

    // ── Multimedia y hardware ──────────────────────────────────────────────
    if (_inSet(text, const {'pausa', 'pausa musica', 'pausa video'})) {
      return const _KeywordAction('media_pause', 'media_control', {'action': 'pause'});
    }
    if (_inSet(text, const {'reproduce', 'reanuda', 'pon play'})) {
      return const _KeywordAction('media_play', 'media_control', {'action': 'play'});
    }
    if (_inSet(text, const {'siguiente', 'siguiente cancion', 'pasa cancion'})) {
      return const _KeywordAction('media_next', 'media_control', {'action': 'next'});
    }
    if (_inSet(text, const {'anterior', 'cancion anterior'})) {
      return const _KeywordAction('media_prev', 'media_control', {'action': 'previous'});
    }
    if (_inSet(text, const {'sube volumen', 'mas volumen', 'sube el volumen'})) {
      return const _KeywordAction('vol_up', 'volume_control', {'action': 'up'});
    }
    if (_inSet(text, const {'baja volumen', 'menos volumen', 'baja el volumen'})) {
      return const _KeywordAction('vol_down', 'volume_control', {'action': 'down'});
    }
    if (_inSet(text, const {'silencio', 'silencia', 'mute'})) {
      return const _KeywordAction('vol_mute', 'volume_control', {'action': 'mute'});
    }
    if (_inSet(text, const {'linterna', 'enciende linterna', 'prende linterna'})) {
      return const _KeywordAction('torch_on', 'toggle_flashlight', {'enabled': true});
    }
    if (_inSet(text, const {'apaga linterna', 'quita linterna'})) {
      return const _KeywordAction('torch_off', 'toggle_flashlight', {'enabled': false});
    }
    return null;
  }

  static bool _inSet(String text, Set<String> options) => options.contains(text);

  static String _normalize(String raw) {
    const accents = {
      'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
    };
    var out = raw.toLowerCase().trim();
    accents.forEach((k, v) => out = out.replaceAll(k, v));
    out = out.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    return out.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}

class _KeywordAction {
  const _KeywordAction(this.key, this.tool, this.args);
  final String key;
  final String tool;
  final Map<String, dynamic> args;
}
