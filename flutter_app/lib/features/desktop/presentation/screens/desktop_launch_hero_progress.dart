import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_motion.dart';

/// Barra de progreso y etapa de instalación del escritorio.
class DesktopLaunchHeroProgress extends StatelessWidget {
  const DesktopLaunchHeroProgress({
    super.key,
    required this.stageLabel,
    required this.progress,
    required this.accentColor,
    required this.colors,
    required this.busy,
  });

  final String stageLabel;
  final double progress;
  final Color accentColor;
  final NanoColors colors;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              stageLabel,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: accentColor,
              ),
            ),
            Text(
              '${(progress * 100).toInt()}%',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Container(
            height: 6,
            color: colors.metalSilver.withValues(alpha: 0.30),
            child: TweenAnimationBuilder<double>(
              duration: NanoMotionDurations.standard,
              curve: NanoMotionCurves.standardDecel,
              tween: Tween<double>(begin: 0, end: progress),
              builder: (context, val, _) {
                return FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: busy ? null : val.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      color: accentColor,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
