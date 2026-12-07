import 'package:flutter/material.dart';
import 'frost_login_surface.dart';
import 'frost_owl_artwork.dart';
import 'nano_animated_logo.dart';

/// Cabecera de autenticación con identidad tipográfica "Nano AI".
///
/// - Logo nativo animado (`NanoAnimatedLogo`) con "Nano" blanco y "AI" degradado.
/// - Ajuste localizado de contraste (halo oscuro suave) para leer el blanco sobre nubes.
/// - El personaje es opcional: se oculta en pantallas cortas sin dejar espacio vacío.
class LoginAuthHeader extends StatelessWidget {
  const LoginAuthHeader({super.key, required this.isLandscape});

  final bool isLandscape;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final compact = media.size.height < 700;
    final showOwl = !compact && !isLandscape;
    final logoSize = compact ? 36.0 : (isLandscape ? 38.0 : 42.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showOwl) ...[
          const FrostOwlArtwork(size: 96),
          const SizedBox(height: 4),
        ],
        // Contraste localizado para el logotipo blanco sobre el fondo de nubes.
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: logoSize * 4.4,
              height: logoSize * 1.7,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(logoSize),
                gradient: RadialGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.32),
                    Colors.black.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
            NanoAnimatedLogo(fontSize: logoSize),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          'Entorno soberano de inteligencia artificial local',
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: compact ? 12.0 : 13.0,
            fontWeight: FontWeight.w500,
            color: FrostLoginSurface.slateBlueGrey,
            height: compact ? 1.2 : 1.3,
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }
}
