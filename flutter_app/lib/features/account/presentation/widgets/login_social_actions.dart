import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';

/// Bloque de accesos secundarios para inicio de sesión con Google o modo local.
///
/// 1. Qué hace: Renderiza el separador «o continúa con» y los botones alternativos.
/// 2. Para qué sirve: Desacopla las opciones de federación y acceso offline de [LoginAccessForm].
/// 3. Cómo funciona: Presenta botones con bordes sutiles Liquid Glass y altura táctil accesible de 50px.
/// 4. Entradas y salidas: Recibe [busy], [onGoogle] y [onLocal].
/// 5. Dependencias: [NanoThemeExtension], [NanoColors].
/// 6. Estado modificado: Ninguno (StatelessWidget puro).
/// 7. Errores controlados: Deshabilita pulsaciones cuando `busy` es verdadero.
/// 8. Responsabilidad arquitectónica: Capa Presentation/Account (accesos federados y locales).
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
    final themeExt = NanoThemeExtension.maybeOf(context);
    final colors = themeExt?.colors ?? const NanoDarkColors();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Divider(
                color: colors.outlineVariant.withValues(alpha: isDark ? 0.30 : 0.40),
                height: 1,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                'o continúa con',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: colors.onSurfaceVariant,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            Expanded(
              child: Divider(
                color: colors.outlineVariant.withValues(alpha: isDark ? 0.30 : 0.40),
                height: 1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 50,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: isDark
                  ? colors.surfaceVariant.withValues(alpha: 0.30)
                  : colors.surface.withValues(alpha: 0.80),
              foregroundColor: colors.onSurface,
              side: BorderSide(
                color: colors.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.50),
                width: 0.9,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                    color: colors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.4),
                      width: 0.6,
                    ),
                  ),
                  child: Text(
                    'G',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: colors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Continuar con Google',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: colors.onSurface,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 50,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: colors.onSurfaceVariant,
              side: BorderSide(
                color: colors.outlineVariant.withValues(alpha: isDark ? 0.25 : 0.40),
                width: 0.8,
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            onPressed: busy ? null : onLocal,
            icon: Icon(
              Icons.phonelink_lock_rounded,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
            label: Text(
              'Continuar en este dispositivo',
              style: TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w500,
                fontSize: 13.5,
                color: colors.onSurfaceVariant,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
