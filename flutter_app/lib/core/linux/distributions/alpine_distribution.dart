// alpine_distribution.dart — Adaptador de Alpine Linux ARM64 al contrato LinuxDistribution.
//
// QUÉ HACE:
// Expone [AlpineManager] bajo la interfaz uniforme [LinuxDistribution] para que
// Nano Linux, Terminal y agentes puedan instalar, iniciar, detener y consultar Alpine.
//
// CÓMO FUNCIONA:
// Delega descarga/verificación/ejecución a [AlpineManager], cachea el estado de
// instalación y lee `/etc/os-release` cuando el rootfs está presente.
//
// POR QUÉ EXISTE:
// Permite integrar Alpine (~3.8 MB) sin duplicar lógica de PRoot ni acoplar la UI (< 150 L).
import 'dart:io';

import '../linux_distribution.dart';
import '../../services/alpine_manager.dart';

class AlpineDistribution implements LinuxDistribution {
  final AlpineManager? _manager;
  bool? _cachedInstalled;

  AlpineDistribution({AlpineManager? manager}) : _manager = manager;

  @override
  String get id => 'Alpine';

  @override
  String get name => 'Alpine Linux';

  @override
  String get architecture => 'aarch64';

  @override
  String get packageBackend => 'apk';

  @override
  String get defaultShell => '/bin/sh';

  @override
  List<String> get initialEnvironment => const [
    'HOME=/root',
    'TERM=xterm-256color',
    'LANG=C.UTF-8',
    'PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin',
  ];

  @override
  Uri get rootfsUri => Uri.parse(AlpineManager.rootfsUrl);

  @override
  String? get expectedSha256 => AlpineManager.expectedSha256;

  @override
  Future<bool> isInstalled() async {
    final mgr = _manager;
    if (mgr == null) return false;
    if (_cachedInstalled == true) return true;
    _cachedInstalled = await mgr.checkInstalled();
    return _cachedInstalled!;
  }

  @override
  Future<void> install({
    required void Function(String stage, int pct) onProgress,
  }) async {
    final mgr = _manager;
    if (mgr == null) {
      throw StateError('AlpineManager no inicializado.');
    }
    _cachedInstalled = await mgr.install(onProgress);
  }

  @override
  Future<void> repair() async {
    await uninstall();
    await install(onProgress: (_, _) {});
  }

  @override
  Future<void> uninstall() async {
    final root = _manager?.alpineRoot;
    if (root != null) {
      final dir = Directory(root);
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    }
    _cachedInstalled = false;
  }

  @override
  Future<LinuxSession> start() async {
    final mgr = _manager;
    if (mgr == null) {
      throw StateError('AlpineManager no inicializado.');
    }
    final ok = await isInstalled();
    return LinuxSession(
      id: 'Alpine-${DateTime.now().millisecondsSinceEpoch}',
      distributionId: id,
      state: ok ? LinuxSessionState.running : LinuxSessionState.failed,
      startedAt: DateTime.now(),
      pid: null,
      rootfsPath: mgr.alpineRoot ?? '',
      command: defaultShell,
    );
  }

  @override
  Future<void> stop() async => _manager?.stop();

  @override
  Future<LinuxDistributionInfo> getInfo() async {
    final root = _manager?.alpineRoot;
    if (root != null) {
      final file = File('$root/etc/os-release');
      if (await file.exists()) {
        return LinuxDistributionInfo.fromOsRelease(
          _parseOsRelease(await file.readAsString()),
        );
      }
    }
    return const LinuxDistributionInfo(
      id: 'alpine',
      name: 'Alpine Linux',
      version: '3.24.4',
      idLike: 'alpine',
      prettyName: 'Alpine Linux v3.24 (ARM64)',
      homeUrl: 'https://alpinelinux.org',
      supportUrl: 'https://wiki.alpinelinux.org',
    );
  }

  Map<String, String> _parseOsRelease(String content) {
    final map = <String, String>{};
    for (final raw in content.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final idx = line.indexOf('=');
      if (idx <= 0) continue;
      var value = line.substring(idx + 1).trim();
      if (value.startsWith('"') && value.endsWith('"') && value.length >= 2) {
        value = value.substring(1, value.length - 1);
      }
      map[line.substring(0, idx).trim()] = value;
    }
    return map;
  }
}
