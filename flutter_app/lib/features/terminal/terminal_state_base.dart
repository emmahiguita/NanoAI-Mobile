part of 'terminal_core.dart';

/// Dueño de recursos por sesión: los componentes prestan estas dependencias.
abstract class _TerminalStateBase extends State<NanoTerminal>
    implements _TerminalOperations {
  TerminalDependencies get _deps =>
      widget.deps ?? TerminalDependencies.instance;

  IBinExecutor? get _shell => _deps.shell;

  RootfsManager? get _rootfs => _deps.rootfs;

  ProotManager? get _proot => _deps.proot;

  KaliManager? get _kali => _deps.kali;

  DockerManager? get _docker => _deps.docker;

  LinuxDistribution? get _ubuntu => _deps.ubuntu;

  LinuxDistribution? get _alpine => _deps.alpine;

  /// TerminalServices para plugins (DIP).
  late final TerminalServices _services = TerminalServices(
    ctx: _ctx,
    out: _out,
    after: _after,
    rootfsEnv: _deps.rootfsEnv,
    getEngine: () => _engine,
    audit: (cmd, tag, data) {},
    getShell: () => _shell,
    getRootfs: () => _rootfs,
    getDocker: () => _docker,
    getKali: () => _kali,
    getProot: () => _proot,
    getUbuntu: () => _ubuntu,
    getAlpine: () => _alpine,
    getToolDispatcher: () => widget.toolDispatcher,
    ensureMcpReady: widget.ensureMcpReady,
    skillContextSource: widget.skillContextSource,
    openPty: (argv, {env, ldPreload}) =>
        _ptyOpen(argv, env: env, ldPreload: ldPreload),
    getDeviceId: () => _devId,
    onClear: () {
      if (mounted) _controller.clear();
    },
    onNavigate: (route) {
      if (!mounted) return;
      final isShellBranch =
          route.startsWith('/dashboard') ||
          route == '/automation' ||
          route.startsWith('/store') ||
          route.startsWith('/models') ||
          route.startsWith('/terminal') ||
          route.startsWith('/database') ||
          route.startsWith('/settings') ||
          route.startsWith('/browser');
      try {
        isShellBranch ? context.go(route) : context.push(route);
      } catch (_) {
        Navigator.of(context).pushNamed(route);
      }
    },
    isMounted: () => mounted,
  );

  final HardwareInfoService _hw = HardwareInfoService();

  Map<String, dynamic>? get _devId => _hw.deviceId;

  FocusNode get _fn => widget.focusNode ?? (_localFn ??= FocusNode());

  TextEditingController get _in =>
      widget.commandController ?? (_localIn ??= TextEditingController());

  FocusNode? _localFn;

  TextEditingController? _localIn;

  final ScrollController _sc = ScrollController();

  final _controller = TerminalSessionController();

  List<TL> get _lines => _controller.lines;

  final _hist = <String>[], _timers = <Timer>[];

  final _ctx = TerminalCtx();

  final _hIdx = Ref<int>(-1);

  bool _ctrl = false, _alive = true;

  bool _initialCmdDone = false;

  LLMEngineClient? _engine;

  PtySession? _pty;

  AnsiTerminal? _ansi;

  CronScheduler? _cron;

  final _cmds = <String, CmdFn>{};

  CommandDispatcher? _dispatcher;

  PtyManager? _ptyManager;

  String get _baseDir {
    final usr = _shell?.usrDir ?? _rootfs?.usrDir ?? '';
    return usr.endsWith('/usr') ? usr.substring(0, usr.length - 4) : usr;
  }

  String get _usrDir => _shell?.usrDir ?? _rootfs?.usrDir ?? '';

  final _bashCwd = Ref<String>('/');

  late final RealFsShell _realFs;

  String get _ps1 {
    final h = _devId?['hostname'] as String? ?? 'oppo';
    String home = _bashCwd.value;
    if (home == '/systemTemp/nano_real_root' || home == '/') {
      home = '~';
    } else if (home.startsWith('/systemTemp/nano_real_root/')) {
      home = home.substring('/systemTemp/nano_real_root'.length);
    }
    return 'nanoai@$h:$home\$ ';
  }

  bool _scrollPending = false;

  bool _autoPtyDone = false;

  bool _lifecycleAllowsPty = true;

  bool get _ptyVisible => widget.visible && _lifecycleAllowsPty;

  bool get _ptyActive => _pty != null && !_pty!.isClosed;

  /// Expone si la sesión actual mantiene un PTY activo para evitar tiras de teclas duplicadas.
  bool get isPtyActive => _ptyActive;

  int _ptyRows = 24, _ptyCols = 80;

  /// Tamaño de fuente dinámico para zoom con dos dedos (7.5sp a 18.0sp).
  double _termFontSize = 11.5;
  double _pinchBaseFontSize = 11.5;

  TextStyle get _termStyle =>
      terminalTextStyle.copyWith(fontSize: _termFontSize);

  final NoarPersistence _noar = NoarPersistence();

  List<Map<String, dynamic>> get _noarLib => _noar.entries;
}
