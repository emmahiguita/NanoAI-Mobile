import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_optical_surface.dart';

/// Banner de restauración si el sistema operativo pausó el escritorio en segundo plano.
class DesktopKillRestoreBanner extends StatelessWidget {
  final NanoColors colors;
  const DesktopKillRestoreBanner({super.key, required this.colors});

  @override
  Widget build(BuildContext context) {
    return NanoOpticalSurface(
      borderRadius: NanoRadius.medium,
      blurSigma: 14,
      borderStrength: 0.60,
      reflectionStrength: 0.30,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(Icons.restore_rounded, color: colors.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'El sistema operativo suspendió el servicio en segundo plano. '
              'Toca arrancar para reactivar el entorno limpio.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                height: 1.35,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Indicador de modo móvil optimizado.
class DesktopCompactMobileHint extends StatelessWidget {
  final NanoColors colors;
  const DesktopCompactMobileHint({super.key, required this.colors});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return NanoOpticalSurface(
      borderRadius: NanoRadius.medium,
      blurSigma: 14,
      borderStrength: 0.50,
      reflectionStrength: 0.25,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(Icons.smartphone_rounded, color: scheme.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Modo móvil activo: la interfaz prioriza el visor y reduce pasos repetidos.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                height: 1.35,
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sección informativa de arquitectura Xvnc / RFB.
class DesktopInfoSection extends StatelessWidget {
  final NanoColors colors;
  const DesktopInfoSection({super.key, required this.colors});

  @override
  Widget build(BuildContext context) {
    return NanoOpticalSurface(
      borderRadius: NanoRadius.medium,
      blurSigma: 14,
      borderStrength: 0.40,
      reflectionStrength: 0.20,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: colors.textSecondary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Xvnc interno proyecta Openbox en el puerto 5901 vía RFB 3.8. '
              'El visor integrado muestra el escritorio en tiempo real con control táctil y teclado.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                height: 1.4,
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
