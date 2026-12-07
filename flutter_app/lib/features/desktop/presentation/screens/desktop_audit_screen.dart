import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/kali_provider.dart';
import '../../../../core/services/package_service.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/nano_ambient_background.dart';
import '../widgets/desktop_audit_apps_panel.dart';
import '../widgets/desktop_audit_cards.dart';
import '../widgets/desktop_audit_header.dart';
import '../widgets/desktop_audit_models.dart';

/// Pantalla de auditoría e instalación de componentes del escritorio NanoAI.
///
/// Cachea `_statusFuture` para evitar llamadas redundantes a `getDesktopStatus()`
/// en cada `setState`, adapta márgenes en modo horizontal y respeta movimiento reducido.
class DesktopAuditScreen extends ConsumerStatefulWidget {
  const DesktopAuditScreen({super.key});

  @override
  ConsumerState<DesktopAuditScreen> createState() => _DesktopAuditScreenState();
}

class _DesktopAuditScreenState extends ConsumerState<DesktopAuditScreen> {
  final PackageService _pkg = const PackageService();
  late Future<DesktopStatus> _statusFuture;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _statusFuture = _pkg.getDesktopStatus();
  }

  Future<void> _run(String label, Future<bool> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = '$label...';
    });

    var ok = false;
    try {
      ok = await action();
    } catch (_) {
      ok = false;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusFuture = _pkg.getDesktopStatus();
          _message = ok
              ? '$label: completado.'
              : '$label: fallo. Revisa red, espacio o repositorios Termux.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return FutureBuilder<DesktopStatus>(
      future: _statusFuture,
      builder: (context, snapshot) {
        final status = snapshot.data;
        final kali = ref.watch(kaliProvider);
        final missing = kali?.missingTools() ?? const <String>[];
        final desktopReady = status?.reachable == true;
        final graphicalReady = status?.graphicalExtras == true;

        return Scaffold(
          backgroundColor: colors.background,
          body: Stack(
            children: [
              Positioned.fill(
                child: isLandscape
                    ? ColoredBox(color: colors.background)
                    : const NanoAmbientBackground(),
              ),
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isLandscape ? 20 : 16,
                        vertical: isLandscape ? 10 : 16,
                      ),
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DesktopAuditHeader(
                                  onBack: () => context.go('/dashboard'),
                                  onDesktop: () => context.go('/desktop'),
                                ),
                                const SizedBox(height: 12),
                                DesktopAuditStatusCard(
                                  status: status,
                                  busy: _busy,
                                  onInstallGraphical: () => _run(
                                    'Instalación gráfica NanoAI',
                                    _pkg.installGraphical,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                DesktopAuditKaliCard(
                                  installed: kali?.isInstalled == true,
                                  summary: kali == null
                                      ? 'Kali no disponible.'
                                      : kali.coverageSummary(),
                                  missingCount: missing.length,
                                ),
                                const SizedBox(height: 12),
                              ],
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: DesktopAuditAppsPanel(
                              apps: kDesktopAuditApps,
                              installedApps: status?.apps ?? const {},
                              busy: _busy,
                              desktopReady: desktopReady,
                              graphicalReady: graphicalReady,
                              onInstall: (pkg) => _run(
                                'Instalando $pkg',
                                () => _pkg.installPackages([pkg]),
                              ),
                              onLaunch: (id) =>
                                  _run('Abriendo $id', () => _pkg.launchApp(id)),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: AnimatedSwitcher(
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              child: _message == null
                                  ? const SizedBox.shrink()
                                  : Padding(
                                      key: ValueKey(_message),
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Text(
                                        _message!,
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          color: colors.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
