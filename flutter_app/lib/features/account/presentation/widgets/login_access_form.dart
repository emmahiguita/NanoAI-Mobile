import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import 'nano_glass_field.dart';
import 'frost_login_button.dart';
import 'login_social_actions.dart';

/// Formulario de acceso con diseño sobrio y jerarquía visual estilo iOS.
///
/// 1. Qué hace: Gestiona los campos de correo y contraseña, validaciones y botón de envío.
/// 2. Para qué sirve: Autentica al usuario en el sistema preservando accesibilidad y seguridad.
/// 3. Cómo funciona: Aplica tema Liquid Glass uniforme y delega acciones sociales a [LoginSocialActions].
/// 4. Entradas y salidas: Recibe controladores [email], [password], estado [busy] y callbacks.
/// 5. Dependencias: [NanoGlassField], [FrostLoginButton], [LoginSocialActions], [NanoThemeExtension].
/// 6. Estado modificado: Ninguno propio (StatelessWidget declarativo).
/// 7. Errores controlados: Muestra tarjeta semántica si el parámetro [error] no es nulo.
/// 8. Responsabilidad arquitectónica: Capa Presentation/Account (formulario principal de login).
class LoginAccessForm extends StatelessWidget {
  const LoginAccessForm({
    super.key,
    required this.email,
    required this.password,
    required this.busy,
    required this.onLogin,
    required this.onGoogle,
    required this.onLocal,
    required this.onForgot,
    this.error,
  });

  final TextEditingController email, password;
  final bool busy;
  final VoidCallback onLogin, onGoogle, onLocal, onForgot;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final themeExt = NanoThemeExtension.maybeOf(context);
    final colors = themeExt?.colors ?? const NanoDarkColors();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final fieldBg = isDark
        ? colors.surfaceVariant.withValues(alpha: 0.40)
        : colors.surface.withValues(alpha: 0.85);
    final fieldBorder = colors.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.45);

    return Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: fieldBg,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          labelStyle: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: colors.onSurfaceVariant,
            decoration: TextDecoration.none,
          ),
          floatingLabelStyle: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: colors.primary,
            decoration: TextDecoration.none,
          ),
          prefixIconColor: colors.onSurfaceVariant,
          prefixIconConstraints: const BoxConstraints(minWidth: 46),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: fieldBorder, width: 0.9),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: fieldBorder, width: 0.9),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: colors.primary, width: 1.4),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: colors.error.withValues(alpha: 0.7), width: 1.0),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: colors.error, width: 1.4),
          ),
        ),
      ),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (error != null) ...[
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: colors.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.error.withValues(alpha: 0.30),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded, color: colors.error, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          error!,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: colors.error,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            NanoGlassField(
              controller: email,
              label: 'Correo electrónico',
              hint: 'nombre@correo.com',
              prefixIcon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              validator: (value) => value == null || !value.contains('@')
                  ? 'Ingresa un correo válido'
                  : null,
            ),
            const SizedBox(height: 12),
            NanoGlassField(
              controller: password,
              label: 'Contraseña',
              isPassword: true,
              prefixIcon: Icons.lock_outline_rounded,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) {
                if (!busy) onLogin();
              },
              validator: (value) => value == null || value.length < 6
                  ? 'Mínimo 6 caracteres'
                  : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: busy ? null : onForgot,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '¿Olvidaste tu contraseña?',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: colors.primary,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            FrostLoginButton(busy: busy, onPressed: onLogin),
            const SizedBox(height: 18),
            LoginSocialActions(
              busy: busy,
              onGoogle: onGoogle,
              onLocal: onLocal,
            ),
          ],
        ),
      ),
    );
  }
}
