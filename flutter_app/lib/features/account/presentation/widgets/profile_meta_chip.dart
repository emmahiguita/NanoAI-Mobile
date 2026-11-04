import 'package:flutter/widgets.dart';
import '../../../../core/theme/design_tokens.dart';

/// Chip de metadatos estilo GitHub Mobile para información secundaria del perfil.
///
/// 1. Qué hace: Muestra un icono de dimensión contenida junto a un texto de valor.
/// 2. Para qué sirve: Estandariza la visualización de correo, ubicación, idioma o plan.
/// 3. Cómo funciona: Dispone un [Row] compacto con espaciado tipográfico Inter 12sp.
/// 4. Entradas y salidas: Recibe [icon], [text] y la paleta [colors].
/// 5. Dependencias: [NanoColors], [NanoThemeExtension].
/// 6. Estado modificado: Ninguno (StatelessWidget puro e inmutable).
/// 7. Errores controlados: Se adapta al flujo de [Wrap] sin desbordamientos de texto.
/// 8. Responsabilidad arquitectónica: Capa Presentation/Account (átomo visual de metadatos).
class ProfileMetaChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final NanoColors colors;

  const ProfileMetaChip({
    super.key,
    required this.icon,
    required this.text,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: colors.onSurfaceVariant.withValues(alpha: 0.70)),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(
            fontFamily: 'Inter',
            color: colors.onSurfaceVariant.withValues(alpha: 0.85),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
