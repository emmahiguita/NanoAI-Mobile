import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/nano_optical_surface.dart';
import '../../../../core/widgets/nano_owl_avatar.dart';

/// Tarjeta Liquid Glass con la información del proyecto y botón de aporte voluntario.
///
/// 1. Qué hace: Muestra el avatar del Búho, la descripción comunitaria y el botón de donación.
/// 2. Para qué sirve: Desacopla la superficie visual de la pantalla anfitriona respetando SRP.
/// 3. Cómo funciona: Renderiza [NanoOpticalSurface] con desenfoque de cristal y feedback táctil.
/// 4. Entradas y salidas: Recibe callback [onDonate].
/// 5. Dependencias: [NanoOpticalSurface], [NanoOwlAvatar], [HapticFeedback], [CupertinoIcons].
/// 6. Estado modificado: Ninguno (StatelessWidget puro).
/// 7. Errores controlados: Restringe el ancho máximo y previene desbordamientos de texto.
/// 8. Responsabilidad arquitectónica: Capa Presentation/Account (componente visual de apoyo).
class SupportCommunityCard extends StatelessWidget {
  final VoidCallback onDonate;

  const SupportCommunityCard({super.key, required this.onDonate});

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return NanoOpticalSurface(
      borderRadius: 24,
      blurSigma: 24,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primary.withValues(alpha: isDark ? 0.12 : 0.08),
              border: Border.all(
                color: colors.primary.withValues(alpha: isDark ? 0.24 : 0.18),
                width: 1.2,
              ),
            ),
            child: const Center(
              child: NanoOwlAvatar(size: 64, state: NanoOwlState.idle),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Un proyecto impulsado por la comunidad',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              fontSize: 19,
              letterSpacing: -0.3,
              color: colors.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Text(
            'Nano Mobile es un sistema de IA y herramientas local-first diseñado para preservar tu privacidad e independencia tecnológica.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w400,
              fontSize: 13.5,
              height: 1.45,
              color: colors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: isDark ? 0.10 : 0.07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colors.primary.withValues(alpha: isDark ? 0.22 : 0.16),
                width: 0.8,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(CupertinoIcons.info_circle, color: colors.primary, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Los aportes voluntarios son 100% libres y no otorgan insignias, suscripciones Pro ni ventajas digitales.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w500,
                      fontSize: 12.5,
                      height: 1.4,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              icon: const Icon(CupertinoIcons.heart_fill, size: 18),
              label: const Text(
                'Hacer aporte voluntario',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
              onPressed: () {
                HapticFeedback.mediumImpact();
                onDonate();
              },
            ),
          ),
        ],
      ),
    );
  }
}
