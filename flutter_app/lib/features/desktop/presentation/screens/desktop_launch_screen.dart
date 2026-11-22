import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/providers/app_providers.dart';
import 'package:nanoai/core/services/package_service.dart';
import 'package:nanoai/core/services/rootfs_manager.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import 'package:nanoai/features/home/buho_wallpaper.dart';

import 'desktop_launch_action_grid.dart';
import 'desktop_launch_hero_card.dart';
import 'desktop_launch_info_sections.dart';
import 'desktop_launch_status_badges.dart';

part 'desktop_launch_screen_controller.part.dart';

/// Pantalla de control y lanzamiento del escritorio Linux integrado.
class DesktopLaunchScreen extends ConsumerStatefulWidget {
  const DesktopLaunchScreen({super.key});

  @override
  ConsumerState<DesktopLaunchScreen> createState() =>
      _DesktopLaunchScreenState();
}

class _DesktopLaunchScreenState extends ConsumerState<DesktopLaunchScreen>
    with SingleTickerProviderStateMixin {
  final RootfsManager _rootfs = RootfsManager.instance;
  final PackageService _pkg = const PackageService();
  Timer? _probeTimer;
  Timer? _stopwatchTimer;
  late final AnimationController _reflectionController;

  bool _busy = false;
  bool _rootfsReady = false;
  bool _desktopReady = false;
  bool _killedByOs = false;
  final int _port = 5901;
  double _progress = 0.0;
  int _elapsedSeconds = 0;

  String _status = 'Comprobando entorno';
  String _detail = 'Verificando archivos base y servicio Xvnc.';
  String _stageLabel = 'Inicializando';

  @override
  void initState() {
    super.initState();
    _reflectionController = AnimationController(
      vsync: this,
      duration: NanoMotionDurations.ambient,
    )..repeat();
    _refresh();
    _probeTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _probeOnly(),
    );
  }

  @override
  void dispose() {
    _probeTimer?.cancel();
    _stopwatchTimer?.cancel();
    _reflectionController.dispose();
    super.dispose();
  }

  void _openVisor() => context.pushReplacement('/desktop/vnc?port=$_port');

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final mobileMode = ref.watch(settingsProvider).desktopMobileMode;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          context.canPop() ? context.pop() : context.go('/dashboard');
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: Padding(
            padding: const EdgeInsets.all(8.0),
            child: GlassSurface(
              interactive: true,
              radius: 16,
              borderWidth: 0.8,
              onTap: () =>
                  context.canPop() ? context.pop() : context.go('/dashboard'),
              child: const Icon(Icons.arrow_back_rounded, size: 20),
            ),
          ),
          title: NanoDrawerHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Escritorio Linux',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  'Xvnc · Terminal Gráfica',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          actions: const [
            SizedBox(width: 56), // Espacio seguro para el Búho flotante
          ],
        ),
        body: Stack(
          children: [
            const Positioned.fill(child: BuhoWallpaper(scrimOpacity: 0.58)),
            SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      DesktopLaunchHeroCard(
                        colors: colors,
                        busy: _busy,
                        vncReady: _desktopReady,
                        status: _status,
                        detail: _detail,
                        stageLabel: _stageLabel,
                        progress: _progress,
                        formattedTime: _formattedTime,
                        reflectionController: _reflectionController,
                        onEnter: _prepareStartAndEnter,
                        onDirectVisor: _openVisor,
                      ),
                      const SizedBox(height: 14),
                      if (_killedByOs) ...[
                        DesktopKillRestoreBanner(colors: colors),
                        const SizedBox(height: 14),
                      ],
                      if (!mobileMode) ...[
                        DesktopStatusBadges(
                          colors: colors,
                          rootfsReady: _rootfsReady,
                          vncReady: _desktopReady,
                          port: _port,
                          formattedTime: _formattedTime,
                          busy: _busy,
                        ),
                        const SizedBox(height: 14),
                        DesktopActionGrid(
                          colors: colors,
                          busy: _busy,
                          vncReady: _desktopReady,
                          onEnter: _prepareStartAndEnter,
                          onDirectVisor: _openVisor,
                          onStop: _stop,
                          onTerminal: () => context.go('/terminal'),
                        ),
                        const SizedBox(height: 14),
                      ],
                      DesktopInfoSection(colors: colors),
                      if (mobileMode) ...[
                        const SizedBox(height: 14),
                        DesktopCompactMobileHint(colors: colors),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
