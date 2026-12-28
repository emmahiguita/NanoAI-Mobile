// kali_manager.dart — Gestión de ciclo de vida, ejecución y auditoría de Kali Linux PRoot.
// QUÉ HACE: Coordina estado, instalación atómica ([KaliInstaller]), ejecución de comandos
//   en PRoot y auditoría de herramientas defensivas (`nmap`, `nuclei`, `subfinder`, `testssl.sh`).
// CÓMO FUNCIONA: Resuelve rutas en `files/nano/distros/kali`, delega descarga/extracción a
//   [KaliInstaller] y ejecuta binarios dentro del rootfs mediante [ProotManager].
// POR QUÉ EXISTE: Orquesta Kali NetHunter Rootless en Android sin root en < 160L (SRP).
library;

import 'dart:io';

import '../../features/terminal/i_bin_executor.dart';
import 'kali_installer.dart';
import 'nano_runtime_api.dart';
import 'proot_manager.dart';

/// Gestiona la instalación y ejecución de Kali Linux ARM64 dentro de un rootfs vía proot.
class KaliManager {
  static const Map<String, List<String>> auditGroups = {
    'Base': ['bash', 'coreutils', 'util-linux', 'procps', 'psmisc', 'file'],
    'Shell': ['vim', 'nano', 'less', 'more', 'man-db', 'tmux', 'screen'],
    'Net': ['openssh', 'curl', 'wget', 'rsync', 'netcat-openbsd', 'socat'],
    'Audit': [
      'nmap',
      'tcpdump',
      'sqlite',
      'openssl',
      'gpg',
      'gnupg',
      'nuclei',
      'subfinder',
      'testssl.sh',
    ],
    'Dev': [
      'git',
      'python3',
      'perl',
      'ruby',
      'nodejs',
      'npm',
      'cargo',
      'gcc',
      'make',
    ],
    'Web': ['lynx', 'w3m'],
  };

  /// URL del build oficial de Kali NetHunter minimal ARM64.
  static const rootfsUrl =
      'https://kali.download/nethunter-images/current/rootfs/kali-nethunter-rootfs-minimal-arm64.tar.xz';

  /// Pin SHA-256 de respaldo (usado solo si SHA256SUMS oficial no responde).
  static const expectedSha256 =
      'd6403a5da175df325611d23af4b92330856059c45454eced7f4cdf3ca6df2e4e';

  final ProotManager _proot;
  final IBinExecutor _shell;
  String? _distDir;
  String? _kaliRoot;
  bool _installed = false;
  bool _downloading = false;

  bool get isInstalled => _installed;
  bool get isDownloading => _downloading;
  String? get kaliRoot => _kaliRoot;

  /// Termina cualquier proceso de PRoot activo en este entorno.
  void stop() => _proot.killAll();

  final void Function(String msg)? onLog;

  KaliManager({
    required ProotManager proot,
    required IBinExecutor shell,
    this.onLog,
  }) : _proot = proot,
       _shell = shell;

  /// Verifica si Kali está instalado comprobando archivos críticos del rootfs.
  Future<bool> checkInstalled() async {
    if (_kaliRoot == null) await _resolveDirs();
    if (_kaliRoot == null) return false;
    const criticalPaths = [
      'bin/bash',
      'bin/sh',
      'usr/bin/apt-get',
      'etc/os-release',
    ];
    for (final rel in criticalPaths) {
      if (!File('$_kaliRoot/$rel').existsSync()) {
        _installed = false;
        return false;
      }
    }
    _installed = true;
    return true;
  }

  /// Descarga, verifica (SHA256SUMS oficial fail-closed) y extrae Kali Linux.
  Future<bool> install(void Function(String stage, int pct) onProgress) async {
    if (_installed) return true;
    if (_kaliRoot == null) await _resolveDirs();
    if (_kaliRoot == null || _distDir == null) return false;

    _downloading = true;
    try {
      final ok = await KaliInstaller.install(
        rootfsUrl: rootfsUrl,
        fallbackSha256: expectedSha256,
        distDir: _distDir!,
        kaliRoot: _kaliRoot!,
        shell: _shell,
        onProgress: onProgress,
        log: log,
      );
      if (!ok) return false;
      _installed = await checkInstalled();
      onProgress('done', _installed ? 100 : 0);
      return _installed;
    } finally {
      _downloading = false;
    }
  }

  /// Lanza un comando dentro de Kali vía proot con streaming.
  Future<int> run(
    String command,
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    if (!_installed) {
      onErr?.call('kali: no instalado. Ejecuta "kali install" primero.');
      return 1;
    }
    return _proot.exec(
      rootfs: _kaliRoot!,
      command: command,
      args: args,
      onOut: onOut,
      onErr: onErr,
    );
  }

  /// Abre una shell interactiva dentro de Kali.
  Future<int> shell({
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) => run('/bin/bash', ['-c', 'exec bash --norc'], onOut: onOut, onErr: onErr);

  Map<String, bool> auditTools() {
    final root = _kaliRoot;
    if (root == null) return const {};
    final out = <String, bool>{};
    for (final group in auditGroups.entries) {
      for (final tool in group.value) {
        final candidates = [
          File('$root/bin/$tool'),
          File('$root/usr/bin/$tool'),
          File('$root/usr/sbin/$tool'),
          File('$root/sbin/$tool'),
        ];
        out[tool] = candidates.any((f) => f.existsSync());
      }
    }
    return out;
  }

  List<String> missingTools() {
    final missing = auditTools().entries
        .where((e) => !e.value)
        .map((e) => e.key)
        .toList()
      ..sort();
    return missing;
  }

  String coverageSummary() {
    final audit = auditTools();
    if (audit.isEmpty) return 'kali audit: rootfs no disponible';
    final installed = audit.values.where((v) => v).length;
    return 'kali audit: $installed/${audit.length} herramientas detectadas';
  }

  void log(String msg) => onLog?.call(msg);

  Future<void> _resolveDirs() async {
    try {
      final base = await NanoRuntimeApi.instance.getFilesDir();
      if (base != null && base.isNotEmpty) {
        _distDir = '$base/distros';
        _kaliRoot = '$_distDir/kali';
      }
    } catch (_) {
      _distDir = null;
      _kaliRoot = null;
    }
  }
}
