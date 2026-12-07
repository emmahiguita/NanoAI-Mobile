// voice_ui_action_approval_gate.dart — Aprobación vocal de acciones UI irreversibles.
//
// QUÉ HACE: mantiene una acción UI pendiente (tool+args) solicitada por el LLM y solo la
// libera tras una frase afirmativa del usuario ("sí", "dale", "confirmo", "hazlo"...).
// CÓMO FUNCIONA: [VoiceAgentTools] consulta [gateIfNeeded] antes de ejecutar y registra
// la acción; el transcript afirmativo pasa por [consumeApproval], que la libera para
// ejecución directa y la marca como ejecutada recientemente (el LLM puede re-invocarla
// sin duplicar). POR QUÉ: cierra el bypass de confirmación de `press_send`, `tap_at`,
// `type_text(submit)` y `dial_phone` (auditoría V12).
library;

import 'voice_agent_system_tools.dart';
import 'voice_agent_ui_tools.dart';

abstract final class VoiceUiActionApprovalGate {
  static (String, Map<String, dynamic>)? _pending;
  static final Map<String, DateTime> _executed = <String, DateTime>{};
  static const Duration _recentWindow = Duration(seconds: 4);
  static final RegExp _affirmative = RegExp(
    r'^(s[ií]|dale|confirmo|confirma|hazlo|de acuerdo|ok|okay|adelante|envi[ao]|si quiero)$',
  );

  static bool _needsConfirmation(String tool, Map<String, dynamic> args) =>
      tool == 'press_send' ||
      tool == 'tap_at' ||
      tool == 'dial_phone' ||
      (tool == 'type_text' && args['submit'] == true);

  /// Bloquea o libera una acción irreversible; `null` si no requiere confirmación.
  static Map<String, dynamic>? gateIfNeeded(
    String tool,
    Map<String, dynamic> args,
  ) {
    if (!_needsConfirmation(tool, args)) return null;
    if (executedRecently(tool, args)) {
      return {'ok': true, 'alreadyExecuted': true, 'action': tool};
    }
    if (_pending != null) {
      return {
        'ok': false,
        'needsConfirmation': true,
        'message': 'Hay una acción pendiente de confirmación vocal.',
      };
    }
    registerPending(tool, args);
    return {
      'ok': false,
      'needsConfirmation': true,
      'message': 'Acción irreversible pendiente: pide confirmación vocal al usuario.',
    };
  }

  static void registerPending(String tool, Map<String, dynamic> args) {
    _pending = (tool, Map<String, dynamic>.from(args));
  }

  /// `true` si esta acción exacta se ejecutó hace menos de 4s (evita doble ejecución).
  static bool executedRecently(String tool, Map<String, dynamic> args) {
    final t = _executed[_key(tool, args)];
    if (t == null) return false;
    if (DateTime.now().difference(t) > _recentWindow) {
      _executed.remove(_key(tool, args));
      return false;
    }
    return true;
  }

  static void markExecuted(String tool, Map<String, dynamic> args) {
    _executed[_key(tool, args)] = DateTime.now();
    if (_executed.length > 30) {
      final cutoff = DateTime.now().subtract(_recentWindow);
      _executed.removeWhere((_, t) => t.isBefore(cutoff));
    }
  }

  /// Si la frase es afirmativa y hay una acción pendiente, la libera y la marca
  /// ejecutada; devuelve `null` si no aplica.
  static (String, Map<String, dynamic>)? consumeApproval(String utterance) {
    final clean = utterance.toLowerCase().trim();
    if (!_affirmative.hasMatch(clean)) return null;
    final held = _pending;
    if (held == null) return null;
    _pending = null;
    markExecuted(held.$1, held.$2);
    return held;
  }

  /// Ejecuta una acción ya aprobada enrutando al dispatcher correcto (sin re-gate).
  static Future<Map<String, dynamic>?> executeApproved(
    String tool,
    Map<String, dynamic> args,
  ) async {
    final sysRes = await VoiceAgentSystemTools.tryExecute(tool, args);
    if (sysRes != null) return sysRes;
    return VoiceAgentUiTools.tryExecute(tool, args);
  }

  static String _key(String tool, Map<String, dynamic> args) {
    final keys = args.keys.toList()..sort();
    return '$tool|${keys.map((k) => '$k=${args[k]}').join('|')}';
  }
}
