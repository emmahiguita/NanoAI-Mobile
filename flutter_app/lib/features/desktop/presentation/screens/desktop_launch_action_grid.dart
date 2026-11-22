import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_optical_surface.dart';

/// Acciones secundarias para visor, detención y terminal.
class DesktopActionGrid extends StatelessWidget {
  final NanoColors colors;
  final bool busy;
  final bool vncReady;
  final VoidCallback onEnter;
  final VoidCallback onDirectVisor;
  final VoidCallback onStop;
  final VoidCallback onTerminal;

  const DesktopActionGrid({
    super.key,
    required this.colors,
    required this.busy,
    required this.vncReady,
    required this.onEnter,
    required this.onDirectVisor,
    required this.onStop,
    required this.onTerminal,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: NanoOpticalSurface(
                borderRadius: NanoRadius.medium,
                blurSigma: 14,
                borderStrength: 0.50,
                reflectionStrength: 0.30,
                onTap: onDirectVisor,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: colors.textPrimary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Visor Directo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: NanoOpticalSurface(
                borderRadius: NanoRadius.medium,
                blurSigma: 14,
                borderStrength: 0.50,
                reflectionStrength: 0.30,
                accent: colors.error,
                onTap: busy ? null : onStop,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.power_settings_new_rounded,
                      size: 18,
                      color: colors.error,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Detener Xvnc',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: colors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        NanoOpticalSurface(
          borderRadius: NanoRadius.medium,
          blurSigma: 12,
          borderStrength: 0.40,
          reflectionStrength: 0.20,
          onTap: onTerminal,
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.terminal_rounded,
                size: 18,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'Ir a Terminal CLI',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
