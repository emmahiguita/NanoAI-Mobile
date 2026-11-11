import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_optical_surface.dart';

/// Botón de acción principal para arrancar o ingresar al escritorio.
class DesktopLaunchHeroButton extends StatelessWidget {
  const DesktopLaunchHeroButton({
    super.key,
    required this.busy,
    required this.vncReady,
    required this.colors,
    required this.onEnter,
  });

  final bool busy;
  final bool vncReady;
  final NanoColors colors;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    return NanoOpticalSurface(
      borderRadius: NanoRadius.medium,
      blurSigma: 14,
      borderStrength: 0.60,
      reflectionStrength: 0.35,
      onTap: busy ? null : onEnter,
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: colors.textPrimary,
                ),
              )
            else
              Icon(
                vncReady ? Icons.launch_rounded : Icons.play_arrow_rounded,
                size: 20,
                color: colors.textPrimary,
              ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                vncReady
                    ? 'Entrar al Escritorio Linux'
                    : 'Arrancar e Iniciar Escritorio',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
