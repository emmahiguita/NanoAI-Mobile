// voice_ui_action_approval_gate.dart — Aprobación vocal con guardia anti-TOCTOU.
//
// QUÉ HACE: mantiene una acción UI irreversible pendiente (tool+args) solicitada por el LLM,
// con caducidad de 30 s, cancelación vocal explícita y verificación anti-TOCTOU de paquete.
// CÓMO FUNCIONA: [VoiceAgentTools] consulta [gateIfNeeded] antes de ejecutar, registra la
// acción y captura en segundo plano el paquete activo; [consumeApproval] la libera solo si no
// expiró y [executeApproved] aborta con `SCREEN_CHANGED_TOCTOU` si cambió la app en foco.
// POR QUÉ EXISTE: cierra el bypass de confirmación y evita toques en pantallas cambiadas.
library;

import '../nano_runtime_api.dart';
import 'voice_agent_system_tools.dart';
import 'voice_agent_ui_tools.dart';

class _PendingUiAction {
  _PendingUiAction(this.tool, this.args, this.createdAt);

  final String tool;
  final Map<String, dynamic> args;
  final DateTime createdAt;
  String? expectedPackage;
}

abstract final class VoiceUiActionApprovalGate {
  static _PendingUiAction? _pending;
  static final Map<String, DateTime> _executed = <String, DateTime>{};
  static const Duration _recentWindow = Duration(seconds: 4);
  static const Duration _pendingTtl = Duration(seconds: 30);

  static final RegExp _affirmative = RegExp(
    r'^(s[ií]|dale|confirmo|confirma|hazlo|de acuerdo|ok|okay|adelante|envi[ao]|si quiero)$',
  );
  static final RegExp _negative = RegExp(
    r'^(no|cancela|cancelar|para|detente|olv[ií]dalo|no lo hagas|abortar)$',
  );

  static bool _needsConfirmation(String tool, Map<String, dynamic> args) =>
      tool == 'press_send' ||
      tool == 'tap_at' ||
      tool == 'long_press_at' ||
      tool == 'dial_phone' ||
      (tool == 'type_text' && args['submit'] == true);

  /// Descarta automáticamente una acción pendiente si superó [_pendingTtl].
  static void _pruneExpired() {
    final held = _pending;
    if (held != null && DateTime.now().difference(held.createdAt) > _pendingTtl) {
      _pending = null;
    }
  }

  /// Bloquea o libera una acción irreversible; `null` si no requiere confirmación.
  static Map<String, dynamic>? gateIfNeeded(
    String tool,
    Map<String, dynamic> args,
  ) {
    _pruneExpired();
    if (!_needsConfirmation(tool, args)) return null;
    if (executedRecently(tool, args)) {
      return {'ok': true, 'alreadyExecuted': true, 'action': tool};
    }
    if (_pending != null) {
      return {
        'ok': false,
        'needsConfirmation': true,
        'message': 'Hay una acción pendiente de confirmación vocal (di "sí" o "cancela").',
      };
    }
    registerPending(tool, args);
    return {
      'ok': false,
      'needsConfirmation': true,
      'message': 'Acción irreversible pendiente: pide confirmación vocal al usuario.',
    };
  }

  /// Registra una acción pendiente y captura el paquete activo para chequeo anti-TOCTOU.
  static void registerPending(String tool, Map<String, dynamic> args) {
    final entry = _PendingUiAction(
      tool,
      Map<String, dynamic>.from(args),
      DateTime.now(),
    );
    _pending = entry;
    NanoRuntimeApi.instance.agentDumpSnapshot().then((snap) {
      final pkg = snap?['package']?.toString().trim() ?? '';
      if (_pending == entry && pkg.isNotEmpty) {
        entry.expectedPackage = pkg;
      }
    }).catchError((_) {});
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

  /// Si la frase es negativa y hay una acción pendiente, la cancela y devuelve `true`.
  static bool consumeCancellation(String utterance) {
    _pruneExpired();
    if (_pending == null) return false;
    final clean = utterance.toLowerCase().trim();
    if (!_negative.hasMatch(clean)) return false;
    _pending = null;
    return true;
  }

  /// Si la frase es afirmativa y hay una acción pendiente vigente, la libera y marca
  /// ejecutada; devuelve `null` si no aplica.
  static (String, Map<String, dynamic>)? consumeApproval(String utterance) {
    _pruneExpired();
    final clean = utterance.toLowerCase().trim();
    if (!_affirmative.hasMatch(clean)) return null;
    final held = _pending;
    if (held == null) return null;
    _pending = null;
    final args = Map<String, dynamic>.from(held.args);
    if (held.expectedPackage != null && held.expectedPackage!.isNotEmpty) {
      args['_expectedPackage'] = held.expectedPackage;
    }
    markExecuted(held.tool, held.args);
    return (held.tool, args);
  }

  /// Ejecuta una acción ya aprobada validando anti-TOCTOU antes de tocar pantalla.
  static Future<Map<String, dynamic>?> executeApproved(
    String tool,
    Map<String, dynamic> args,
  ) async {
    final expectedPkg = (args['_expectedPackage'] ?? '').toString().trim();
    final cleanArgs = Map<String, dynamic>.from(args)..remove('_expectedPackage');

    if (expectedPkg.isNotEmpty && tool != 'dial_phone') {
      final snap = await NanoRuntimeApi.instance.agentDumpSnapshot();
      final currentPkg = snap?['package']?.toString().trim() ?? '';
      if (currentPkg.isNotEmpty && currentPkg != expectedPkg) {
        return {
          'ok': false,
          'code': 'SCREEN_CHANGED_TOCTOU',
          'expectedPackage': expectedPkg,
          'currentPackage': currentPkg,
          'message': 'La aplicación en pantalla cambió antes de confirmar; acción cancelada.',
        };
      }
    }
    final sysRes = await VoiceAgentSystemTools.tryExecute(tool, cleanArgs);
    if (sysRes != null) return sysRes;
    return VoiceAgentUiTools.tryExecute(tool, cleanArgs);
  }

  static String _key(String tool, Map<String, dynamic> args) {
    final keys = args.keys.where((k) => k != '_expectedPackage').toList()..sort();
    return '$tool|${keys.map((k) => '$k=${args[k]}').join('|')}';
  }
}
