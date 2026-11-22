import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/core/widgets/nano_optical_surface.dart';
import 'desktop_launch_hero_button.dart';
import 'desktop_launch_hero_progress.dart';

/// Tarjeta principal de estado y acción del Escritorio Linux.
class DesktopLaunchHeroCard extends StatelessWidget {
  final NanoColors colors;
  final bool busy;
  final bool vncReady;
  final String status;
  final String detail;
  final String stageLabel;
  final double progress;
  final String formattedTime;
  final AnimationController reflectionController;
  final VoidCallback onEnter;
  final VoidCallback onDirectVisor;

  const DesktopLaunchHeroCard({
    super.key,
    required this.colors,
    required this.busy,
    required this.vncReady,
    required this.status,
    required this.detail,
    required this.stageLabel,
    required this.progress,
    required this.formattedTime,
    required this.reflectionController,
    required this.onEnter,
    required this.onDirectVisor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accentColor = vncReady
        ? colors.accentMint
        : (busy ? scheme.primary : colors.textPrimary);

    return RepaintBoundary(
      child: NanoOpticalSurface(
        borderRadius: NanoRadius.large,
        blurSigma: 18,
        borderStrength: 0.65,
        reflectionStrength: 0.35,
        reflectionController: reflectionController,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                NanoOpticalSurface(
                  geometry: NanoSurfaceGeometry.circle,
                  blurSigma: 10,
                  borderStrength: 0.50,
                  reflectionStrength: 0.30,
                  child: SizedBox(
                    width: 46,
                    height: 46,
                    child: Icon(
                      vncReady
                          ? Icons.desktop_windows_rounded
                          : (busy
                              ? Icons.sync_rounded
                              : Icons.computer_rounded),
                      color: accentColor,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: NanoMotionDurations.quick,
                              child: Text(
                                status,
                                key: ValueKey(status),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 16.0,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                          ),
                          if (busy) const SizedBox(width: 8),
                          if (busy)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                color: scheme.surfaceContainerHigh,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.timer_outlined,
                                    size: 12,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    formattedTime,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.0,
                          color: colors.textSecondary,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DesktopLaunchHeroProgress(
              stageLabel: stageLabel,
              progress: progress,
              accentColor: accentColor,
              colors: colors,
              busy: busy,
            ),
            const SizedBox(height: 18),
            DesktopLaunchHeroButton(
              busy: busy,
              vncReady: vncReady,
              colors: colors,
              onEnter: onEnter,
            ),
          ],
        ),
      ),
    );
  }
}
