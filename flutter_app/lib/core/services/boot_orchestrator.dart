import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:nanoai/core/config/app_boot_profile.dart';
import 'package:nanoai/core/services/boot_desktop_assets.dart';
import 'package:nanoai/core/services/boot_package_catalog.dart';
import 'package:nanoai/core/services/boot_vnc_setup.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/services/package_service.dart';
import 'package:nanoai/core/services/rootfs_manager.dart';

/// Coordina tareas de arranque que tocan canales nativos, disco y assets.
///
/// Se ejecuta después del primer frame de Flutter para no bloquear el render
/// inicial, delegando paquetes, entorno X11/VNC y assets de escritorio en
/// colaboradores especializados (`BootVncSetup`, `BootDesktopAssets`).
class BootOrchestrator {
  BootOrchestrator({
    RootfsManager? rootfs,
    PackageService packageService = const PackageService(),
    BootVncSetup vncSetup = const BootVncSetup(),
    BootDesktopAssets? desktopAssets,
  }) : _rootfs = rootfs ?? RootfsManager.instance,
       _packageService = packageService,
       _vncSetup = vncSetup,
       _desktopAssets =
           desktopAssets ?? BootDesktopAssets(vncSetup: vncSetup);

  final RootfsManager _rootfs;
  final PackageService _packageService;
  final BootVncSetup _vncSetup;
  final BootDesktopAssets _desktopAssets;

  /// Verifica capacidades nativas y prepara el rootfs existente sin bloquear el arranque.
  Future<void> run() async {
    try {
      final runtimeInfo = await NanoRuntimeApi.instance.handshake();

      if (Platform.isIOS || !runtimeInfo.supports('rootfs')) {
        debugPrint(
          '[boot] iOS / sin capacidad rootfs: NanoLinux provisioning SKIPPED.',
        );
        return;
      }

      if (AppBootProfile.current.skipsLinuxProvisioning) {
        debugPrint(
          '[boot] perfil=${AppBootProfile.current.name}: NanoLinux '
          'provisioning SKIPPED (no requerido para este perfil). '
          'Un fallo de Linux NO tumba el arranque: '
          'NanoRuntime y NanoAutomation ya están operativos.',
        );
        return;
      }

      final installed = await _rootfs.checkInstalled();
      if (installed) {
        _desktopAssets.setupBashrc(_rootfs.usrDir);
        debugPrint(
          '[boot] rootfs listo en ${_rootfs.usrDir}. Servicios Linux bajo demanda habilitados.',
        );
      } else {
        debugPrint(
          '[boot] rootfs no instalado. Se provisionará bajo demanda al acceder a Terminal/Linux.',
        );
      }
    } catch (e, st) {
      debugPrint('[boot] startup failed: $e');
      debugPrint('$st');
    }
  }

  /// Provisiona el entorno de escritorio completo y paquetes de runtime
  /// bajo demanda (ej. al abrir DesktopLaunchScreen o herramientas avanzadas).
  Future<void> ensureLinuxEnvironmentOnDemand() async {
    try {
      await _ensureRootfs();
      if (!_rootfs.isInstalled) return;

      _desktopAssets.setupBashrc(_rootfs.usrDir);
      await _ensureEssentialPackages();
      await _ensureDesktopEnvironment();
      await _ensureRuntimeLibraries();
      await _desktopAssets.deployDesktopEyeCandy(_rootfs.usrDir);
    } catch (e, st) {
      debugPrint('[boot] on-demand linux provisioning failed: $e');
      debugPrint('$st');
    }
  }

  Future<void> _ensureRootfs() async {
    final installed = await _rootfs.checkInstalled();
    if (installed) {
      debugPrint('[boot] rootfs already installed at ${_rootfs.usrDir}');
      return;
    }

    debugPrint('[boot] rootfs missing; starting background bootstrap...');
    await _rootfs.install();
    debugPrint(
      '[boot] auto-bootstrap: ${_rootfs.isInstalled ? "OK" : "FAILED"}',
    );
  }

  Future<void> _ensureEssentialPackages() async {
    final usr = _rootfs.usrDir;
    if (usr == null) return;

    final missing = <String>[];
    for (final package in BootPackageCatalog.essentialPackages) {
      if (!File('$usr/bin/$package').existsSync()) missing.add(package);
    }

    if (missing.isEmpty) {
      debugPrint('[boot] essential packages already installed');
      return;
    }

    debugPrint('[boot] installing packages: ${missing.join(", ")}...');
    final ok = await _packageService.installPackages(missing);
    debugPrint('[boot] essential package install: ${ok ? "OK" : "FAILED"}');
  }

  Future<void> _ensureDesktopEnvironment() async {
    final usr = _rootfs.usrDir;
    if (_vncSetup.isDesktopReady(usr)) {
      debugPrint('[boot] desktop already installed');
      await _vncSetup.prepare(usr);
      debugPrint('[boot] desktop ready; VNC starts from Desktop shortcut');
      return;
    }

    debugPrint('[boot] installing VNC desktop...');
    final ok = await _packageService.installGraphical();
    debugPrint('[boot] desktop install: ${ok ? "OK" : "FAILED"}');
    if (!ok) return;

    await _vncSetup.prepare(usr);
    debugPrint(
      '[boot] desktop installed and ready; VNC starts from Desktop shortcut',
    );
  }

  /// Instala librerías de runtime completas de forma idempotente usando
  /// `ffmpeg` y `.runtime-libs-attempted` para evitar bucles con ANR.
  Future<void> _ensureRuntimeLibraries() async {
    final usr = _rootfs.usrDir;
    if (usr == null) return;

    if (File('$usr/bin/ffmpeg').existsSync()) {
      debugPrint('[boot] runtime libraries already installed');
      return;
    }

    final attempted = File('$usr/.runtime-libs-attempted');
    if (attempted.existsSync()) {
      debugPrint(
        '[boot] runtime libraries install: SKIPPED (intento previo falló)',
      );
      return;
    }

    const packages = BootPackageCatalog.runtimePackages;
    debugPrint(
      '[boot] installing runtime libraries (${packages.length} packages)...',
    );
    final ok = await _packageService.installPackages(packages);
    if (!ok) {
      try {
        attempted.writeAsStringSync('1');
      } catch (_) {
        // Best effort: sin marcador, el próximo arranque reintentará.
      }
    }
    debugPrint('[boot] runtime libraries install: ${ok ? "OK" : "FAILED"}');
  }
}
