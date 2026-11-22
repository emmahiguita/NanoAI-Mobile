import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/nano_optical_surface.dart';

/// Barra superior Liquid Glass de la pantalla de auditoría del escritorio.
class DesktopAuditHeader extends StatelessWidget {
  const DesktopAuditHeader({
    super.key,
    required this.onBack,
    required this.onDesktop,
  });

  final VoidCallback onBack;
  final VoidCallback onDesktop;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Row(
      children: [
        _CircleActionButton(
          tooltip: 'Volver al dashboard',
          icon: Icons.arrow_back_rounded,
          onTap: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              stops: const [0.0, 0.65, 0.85, 1.0],
              colors: [
                colors.textPrimary,
                colors.textPrimary,
                colors.accentSky,
                colors.accentCyan,
              ],
            ).createShader(rect),
            child: const Text(
              'Auditoría Escritorio',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _CircleActionButton(
          tooltip: 'Abrir escritorio',
          icon: Icons.desktop_windows_rounded,
          onTap: onDesktop,
        ),
      ],
    );
  }
}

class _CircleActionButton extends StatelessWidget {
  const _CircleActionButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        label: tooltip,
        button: true,
        child: NanoOpticalSurface(
          geometry: NanoSurfaceGeometry.circle,
          blurSigma: 10,
          borderStrength: 0.65,
          reflectionStrength: 0.50,
          accent: colors.accentSky,
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: colors.textPrimary),
          ),
        ),
      ),
    );
  }
}
