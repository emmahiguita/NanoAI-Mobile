// terminalservices.dart — Contenedor de dependencias desacoplado para plugins de terminal (DIP/ISP).
//
// QUÉ HACE: Expone las capacidades del entorno (shell, rootfs, contenedores,
// identidad del dispositivo, dispatcher de herramientas, motor LLM y PTY) a los
// plugins de terminal sin acoplarlos a `NanoTerminalState`.
// CÓMO FUNCIONA: Usa getters lazy (`_getShell`, `_getDeviceId`, `_isMounted`, etc.)
// para leer siempre el estado vivo sin capturar snapshots nulos o desactualizados.
// POR QUÉ EXISTE: Aplica inversión de dependencias manteniendo cada plugin pequeño
// y testable sin importar el árbol de widgets.
import 'i_bin_executor.dart';
import '../automation/engine/execution/agent_tool_dispatcher.dart';
import '../../core/services/rootfs_manager.dart';
import '../../core/services/docker_manager.dart';
import '../../core/services/kali_manager.dart';
import '../../core/services/proot_manager.dart';
import '../../core/linux/linux_distribution.dart';
import 'terminal_types.dart';

/// Contenedor de dependencias inyectado a cada plugin de la terminal.
class TerminalServices {
  final TerminalCtx ctx;
  final void Function(String, Ln) out;
  final void Function(Duration, void Function()) after;

  final IBinExecutor? Function()? _getShell;
  final RootfsManager? Function()? _getRootfs;
  final IBinExecutor? _shell;
  final RootfsManager? _rootfs;
  IBinExecutor? get shell => _getShell?.call() ?? _shell;
  RootfsManager? get rootfs => _getRootfs?.call() ?? _rootfs;

  /// Identidad del dispositivo poblada asíncronamente; getter evita snapshot nulo.
  final Map<String, dynamic>? Function()? _getDeviceId;
  final Map<String, dynamic>? _deviceId;
  Map<String, dynamic>? get deviceId => _getDeviceId?.call() ?? _deviceId;

  final DockerManager? Function()? _getDocker;
  final KaliManager? Function()? _getKali;
  final ProotManager? Function()? _getProot;
  final DockerManager? _docker;
  final KaliManager? _kali;
  final ProotManager? _proot;
  DockerManager? get docker => _getDocker?.call() ?? _docker;
  KaliManager? get kali => _getKali?.call() ?? _kali;
  ProotManager? get proot => _getProot?.call() ?? _proot;

  final LinuxDistribution? Function()? _getUbuntu;
  final LinuxDistribution? _ubuntu;
  LinuxDistribution? get ubuntu => _getUbuntu?.call() ?? _ubuntu;

  final LinuxDistribution? Function()? _getAlpine;
  final LinuxDistribution? _alpine;
  LinuxDistribution? get alpine => _getAlpine?.call() ?? _alpine;

  final AgentToolDispatcher? Function()? _getToolDispatcher;
  final AgentToolDispatcher? _toolDispatcher;
  AgentToolDispatcher? get toolDispatcher =>
      _getToolDispatcher?.call() ?? _toolDispatcher;

  final void Function() onClear;
  final void Function(String route) onNavigate;
  final Map<String, String> Function({
    String? ldPreload,
    Map<String, String>? extra,
  })
  rootfsEnv;
  final Object? Function() getEngine;
  final void Function(String, String, String) audit;
  final Map<String, String> helpTexts;

  /// Estado de montaje vivo de la vista propietaria; getter evita snapshot congelado.
  final bool Function()? _isMounted;
  final bool _mounted;
  bool get mounted => _isMounted?.call() ?? _mounted;
  final Future<void> Function()? ensureMcpReady;
  final Future<String> Function(String query)? skillContextSource;

  /// Abre una sesión interactiva PTY con los argumentos dados.
  final Future<void> Function(
    List<String> argv, {
    Map<String, String>? env,
    String? ldPreload,
  })?
  openPty;

  TerminalServices({
    required this.ctx,
    required this.out,
    required this.after,
    required this.rootfsEnv,
    required this.getEngine,
    required this.audit,
    IBinExecutor? shell,
    RootfsManager? rootfs,
    Map<String, dynamic>? deviceId,
    Map<String, dynamic>? Function()? getDeviceId,
    DockerManager? docker,
    KaliManager? kali,
    ProotManager? proot,
    LinuxDistribution? ubuntu,
    LinuxDistribution? alpine,
    IBinExecutor? Function()? getShell,
    RootfsManager? Function()? getRootfs,
    DockerManager? Function()? getDocker,
    KaliManager? Function()? getKali,
    ProotManager? Function()? getProot,
    LinuxDistribution? Function()? getUbuntu,
    LinuxDistribution? Function()? getAlpine,
    AgentToolDispatcher? toolDispatcher,
    AgentToolDispatcher? Function()? getToolDispatcher,
    this.openPty,
    void Function()? onClear,
    void Function(String)? onNavigate,
    bool mounted = true,
    bool Function()? isMounted,
    this.ensureMcpReady,
    this.skillContextSource,
    Map<String, String>? helpTexts,
  }) : _shell = shell,
       _rootfs = rootfs,
       _deviceId = deviceId,
       _getDeviceId = getDeviceId,
       _docker = docker,
       _kali = kali,
       _proot = proot,
       _ubuntu = ubuntu,
       _alpine = alpine,
       _getShell = getShell,
       _getRootfs = getRootfs,
       _getDocker = getDocker,
       _getKali = getKali,
       _getProot = getProot,
       _getUbuntu = getUbuntu,
       _getAlpine = getAlpine,
       _toolDispatcher = toolDispatcher,
       _getToolDispatcher = getToolDispatcher,
       _mounted = mounted,
       _isMounted = isMounted,
       onClear = onClear ?? _noop,
       onNavigate = onNavigate ?? _noopStr,
       helpTexts = helpTexts ?? {};

  static void _noop() {}
  static void _noopStr(String _) {}
}
