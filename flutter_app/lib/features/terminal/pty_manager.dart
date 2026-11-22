import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import '../../core/services/pty_shell.dart';
import '../../core/services/rootfs_manager.dart';
import '../../core/services/terminal_audit_logger.dart';
import 'ansi_terminal.dart';
import 'i_bin_executor.dart';
import 'pty_executable_resolver.dart';

part 'pty_manager_session.part.dart';

/// Single-responsibility: owns the PTY session lifecycle.
/// Extracted from _TermState. Handles open, close, resize, signal,
/// and ANSI buffer management.
class PtyManager {
  PtySession? _session;
  List<String>? _activeArgv;
  AnsiTerminal? _ansi;
  StreamSubscription<Uint8List>? _outputSub;
  StreamSubscription<void>? _doneSub;

  final RootfsManager? rootfs;
  final IBinExecutor? shell;
  final Map<String, String> Function({
    String? ldPreload,
    Map<String, String>? extra,
  })
  rootfsEnv;
  final void Function(String title)? onTitle;
  final void Function(String cwd)? onCwd;
  final TerminalAuditLogger? logger;
  final void Function()? onSessionEnd;

  PtyManager({
    this.rootfs,
    this.shell,
    required this.rootfsEnv,
    this.onTitle,
    this.onCwd,
    this.logger,
    this.onSessionEnd,
  });

  bool get isActive => _session != null && !_session!.isClosed;
  bool get isAntigravitySession {
    final command = _activeArgv?.join(' ').toLowerCase() ?? '';
    return command.contains(RegExp(r'(^|[ /])(agy|opencode|codex)([ ;]|$)')) ||
        command.contains('antigravity');
  }

  PtySession? get session => _session;
  AnsiTerminal? get ansi => _ansi;

  bool _opening = false;
  bool _disposed = false;
  Future<void>? _closeFuture;

  /// Open a PTY session with the given command.
  Future<bool> open(
    List<String> argv, {
    Map<String, String>? env,
    String? ldPreload,
    String? traceId,
  }) async {
    if (_opening || _disposed) {
      logger?.event(
        'pty.manager.open.rejected',
        layer: 'pty-manager',
        traceId: traceId,
        argv: argv,
        data: {'opening': _opening, 'disposed': _disposed},
      );
      return false;
    }
    logger?.event(
      'pty.manager.open.start',
      layer: 'pty-manager',
      traceId: traceId,
      argv: argv,
    );
    _opening = true;
    try {
      await close();

      final resolvedArgv = PtyExecutableResolver.resolve(
        argv,
        rootfs: rootfs,
        shell: shell,
      );
      if (resolvedArgv == null) {
        logger?.event(
          'pty.manager.open.resolve_failed',
          layer: 'pty-manager',
          traceId: traceId,
          argv: argv,
        );
        return false;
      }

      final effectiveLdPreload =
          (rootfs?.isInstalled == true) ? ldPreload : null;
      final defaultEnv = rootfsEnv(ldPreload: effectiveLdPreload);
      if (env != null) defaultEnv.addAll(env);

      final ses = await PtySession.open(
        argv: resolvedArgv,
        env: defaultEnv,
        ldPreload: effectiveLdPreload,
        rows: 24,
        cols: 80,
        logger: logger,
        traceId: traceId,
      );

      if (_disposed) {
        await ses.close();
        return false;
      }

      _wireAnsiTerminal(ses, resolvedArgv);

      logger?.event(
        'pty.manager.open.ok',
        layer: 'pty-manager',
        traceId: traceId,
        argv: resolvedArgv,
      );
      return true;
    } catch (e, st) {
      logger?.event(
        'pty.manager.open.error',
        layer: 'pty-manager',
        traceId: traceId,
        argv: argv,
        error: e,
        stackTrace: st,
      );
      return false;
    } finally {
      _opening = false;
    }
  }

  /// Close the active PTY session. Idempotent.
  Future<void> close() async {
    final pendingClose = _closeFuture;
    if (pendingClose != null) {
      await pendingClose;
      return;
    }

    final s = _session;
    if (s == null) {
      logger?.event('pty.manager.close.noop', layer: 'pty-manager');
      return;
    }
    final closeFuture = _closeActiveSession(s);
    _closeFuture = closeFuture;
    try {
      await closeFuture;
    } finally {
      if (identical(_closeFuture, closeFuture)) {
        _closeFuture = null;
      }
    }
  }

  void write(List<int> bytes) => _session?.writeBytes(bytes);

  void resize(int w, int h, {double? cellW, double? cellH}) =>
      _resize(w, h, cellW: cellW, cellH: cellH);

  void signal(int sig) => _session?.signal(sig);

  void pausePolling() => _session?.pausePolling();

  void resumePolling() => _session?.resumePolling();

  void handleLifecycleState(AppLifecycleState state) =>
      _handleLifecycleState(state);

  void dispose() => _disposeInternal();
}
