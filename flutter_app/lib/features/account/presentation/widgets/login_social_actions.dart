import 'package:flutter/material.dart';
import 'frost_login_surface.dart';

/// Bloque de accesos alternativos para inicio de sesión con Google o modo local.
///
/// Qué hace: Renderiza el separador «o continúa con» y los botones `Continuar con Google`
/// y `Continuar en este dispositivo`.
/// Cómo se conecta: Se integra al final de `LoginAccessForm` recibiendo `busy`,
/// `onGoogle` y `onLocal`.
/// Por qué toma estas decisiones: Usa superficies translúcidas blanco hielo con
/// bordes finos azulados (`#C6D9F7`) y texto en azul marino profundo (`#091B4A`).
class LoginSocialActions extends StatelessWidget {
  final bool busy;
  final VoidCallback onGoogle;
  final VoidCallback onLocal;

  const LoginSocialActions({
    super.key,
    required this.busy,
    required this.onGoogle,
    required this.onLocal,
  });

  @override
  Widget build(BuildContext context) {
    const borderColor = Color(0xFFC6D9F7);
    final compact = MediaQuery.sizeOf(context).height < 660;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Expanded(
              child: Divider(color: Color(0xFFCEDDF5), height: 1),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'o continúa con',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: FrostLoginSurface.slateBlueGrey,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            Expanded(
              child: Divider(color: Color(0xFFCEDDF5), height: 1),
            ),
          ],
        ),
        SizedBox(height: compact ? 8 : 14),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.85),
              foregroundColor: FrostLoginSurface.deepNavy,
              side: const BorderSide(color: borderColor, width: 1.0),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            onPressed: busy ? null : onGoogle,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: FrostLoginSurface.iceWhite,
                    shape: BoxShape.circle,
                    border: Border.all(color: borderColor, width: 0.8),
                  ),
                  child: const Text(
                    'G',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: FrostLoginSurface.nanoBlue,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Flexible(
                  child: Text(
                    'Continuar con Google',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: FrostLoginSurface.deepNavy,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: compact ? 6 : 10),
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: FrostLoginSurface.silverBlue.withValues(alpha: 0.45),
              foregroundColor: FrostLoginSurface.deepNavy,
              side: const BorderSide(color: borderColor, width: 0.9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            onPressed: busy ? null : onLocal,
            icon: const Icon(
              Icons.phonelink_lock_rounded,
              size: 18,
              color: FrostLoginSurface.nanoBlue,
            ),
            label: const Text(
              'Continuar en este dispositivo',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
                color: FrostLoginSurface.deepNavy,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
