import 'package:flutter/material.dart';
import 'frost_login_surface.dart';
import 'frost_owl_artwork.dart';

/// Cabecera institucional de autenticación protagonizada por Nano Owl.
///
/// Qué hace: Presenta a Nano Owl con su halo azul cósmico y plumas laterales
/// mediante `FrostOwlArtwork`, seguido del título `Nano AI` y subtítulo breve.
/// Cómo se conecta: Se integra en la zona superior de `LoginPageLayout`.
/// Por qué toma estas decisiones: Ajusta dinámicamente el tamaño de Nano Owl
/// según la altura útil y el estado del teclado para que nunca invada los
/// campos del formulario ni provoque desbordamientos con texto ampliado.
class LoginAuthHeader extends StatelessWidget {
  const LoginAuthHeader({super.key, required this.isLandscape});

  final bool isLandscape;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboardOpen = media.viewInsets.bottom > 40;
    final compactHeight = media.size.height < 640 || keyboardOpen;
    final owlSize = compactHeight
        ? 104.0
        : (isLandscape ? 132.0 : 152.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        FrostOwlArtwork(size: owlSize),
        SizedBox(height: compactHeight ? 6 : 10),
        const Text(
          'Nano AI',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 27,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
            color: FrostLoginSurface.deepNavy,
            decoration: TextDecoration.none,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Entorno soberano de inteligencia artificial local',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.0,
            fontWeight: FontWeight.w500,
            color: FrostLoginSurface.slateBlueGrey,
            height: 1.3,
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }
}
