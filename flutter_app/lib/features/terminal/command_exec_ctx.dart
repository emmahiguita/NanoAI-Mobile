import 'package:flutter/widgets.dart';
import '../../core/services/pty_shell.dart';
import '../../core/services/rootfs_manager.dart';
import '../../core/services/terminal_audit_logger.dart';
import 'command_dispatcher.dart';
import 'i_bin_executor.dart';
import 'real_fs_shell.dart';
import 'terminal_types.dart';

/// Bundle de dependencias pasado a [CommandExecutor] (DIP).
///
/// Los campos mutables propiedad del estado (`historyIndex`, `bashCwd`) se pasan
/// mediante [Ref] para que sus mutaciones sobrevivan a la instancia por llamada.
class CmdExecCtx {
  // ── Salida y temporizadores ──
  final void Function(String, Ln) out;
  final void Function(Duration, void Function()) after;

  // ── PTY (actualizado antes de cada execute()) ──
  PtySession? pty;
  bool ptyActive;
  final Future<void> Function() closePty;
  final Future<void> Function(List<String> argv)? openPty;

  // ── Prompt e historial ──
  String ps1;
  final List<String> history;
  Ref<int> historyIndex;
  final TextEditingController input;

  // ── Biblioteca Noar ──
  final void Function(String, String) saveToNoar;
  final String Function(String) tagFor;

  // ── Despacho ──
  final CommandDispatcher? dispatcher;
  final bool Function(String) hasShellOps;

  // ── Shell y rootfs ──
  final IBinExecutor? shell;
  Ref<String> bashCwd;
  final RootfsManager? rootfs;

  /// Filesystem shell real del host (desktop Linux/macOS); `null` en Android.
  final RealFsShell? realFs;

  /// `true` si la plataforma es Android (inyectado para pruebas).
  final bool isAndroid;
  final Map<String, String> Function({
    String? ldPreload,
    Map<String, String>? extra,
  })
  rootfsEnv;
  final void Function(ShellResult) shellOut;

  // ── Tokenizador ──
  final List<String> Function(String) tokenize;

  // ── Registro de comandos ──
  final TerminalCtx ctx;
  final Map<String, CmdFn> cmds;

  // ── Auditoría y ciclo de vida ──
  final TerminalAuditLogger? audit;
  bool alive;

  CmdExecCtx({
    required this.out,
    required this.after,
    required this.pty,
    required this.ptyActive,
    required this.closePty,
    this.openPty,
    required this.ps1,
    required this.history,
    required this.historyIndex,
    required this.input,
    required this.saveToNoar,
    required this.tagFor,
    required this.dispatcher,
    required this.hasShellOps,
    required this.shell,
    required this.bashCwd,
    required this.rootfs,
    this.realFs,
    this.isAndroid = false,
    required this.rootfsEnv,
    required this.shellOut,
    required this.tokenize,
    required this.ctx,
    required this.cmds,
    required this.audit,
    required this.alive,
  });
}

/// Holder mutable compartido entre `_TermState` y el pipeline de ejecución.
final class Ref<T> {
  Ref(this.value);
  T value;
}
