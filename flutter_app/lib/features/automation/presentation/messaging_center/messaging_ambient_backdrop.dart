import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';

/// Fondo Material Expressive estático del panel de WhatsApp.
///
/// QUÉ: conserva el paisaje original de hielo, el cristal y el fundido visual profesional.
/// CÓMO: compone una imagen cacheada y dos gradientes aislados del resto.
/// POR QUÉ: mantiene el hub de mensajería limpio y sin distracciones visuales.
class MessagingAmbientBackdrop extends StatelessWidget {
  final bool isDark;

  const MessagingAmbientBackdrop({super.key, required this.isDark});

  /// Atenúa la imagen detrás de la cabecera para priorizar la lectura.
  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final colors = NanoThemeExtension.maybeOf(context)?.colors;
    final fadeColor = isDark
        ? (colors?.background ?? const Color(0xFF09111F))
        : const Color(0xFFF8FAFC);

    return Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: Alignment.topCenter,
          child: RepaintBoundary(
            child: SizedBox(
              width: double.infinity,
              height: landscape ? 238 : 340,
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/automation/messaging_ice_header.webp',
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      filterQuality: FilterQuality.medium,
                      cacheWidth:
                          (MediaQuery.sizeOf(context).width *
                                  MediaQuery.devicePixelRatioOf(context))
                              .round()
                              .clamp(360, 1080),
                      color: isDark
                          ? fadeColor.withValues(alpha: 0.72)
                          : fadeColor.withValues(alpha: 0.68),
                      colorBlendMode: BlendMode.srcATop,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.52, 0.80, 1.0],
                          colors: [
                            fadeColor.withValues(alpha: 0),
                            fadeColor.withValues(alpha: 0.04),
                            fadeColor.withValues(alpha: 0.58),
                            fadeColor,
                          ],
                        ),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withValues(
                              alpha: isDark ? 0.02 : 0.14,
                            ),
                            Colors.transparent,
                            const Color(
                              0xFFBFDBFE,
                            ).withValues(alpha: isDark ? 0.025 : 0.07),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
