import 'package:flutter/material.dart';
import 'frost_login_button.dart';
import 'frost_login_surface.dart';
import 'login_social_actions.dart';
import 'nano_glass_field.dart';

/// Formulario de acceso compacto con superficie Liquid Glass sutil.
///
/// - Campos de 48 dp, tipografía 14 sp e iconos 18–20 dp.
/// - Márgenes internos 16 dp y separación 10–12 dp.
/// - Conserva validación, recuperación, Google y acceso local sin cambios funcionales.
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

  static OutlineInputBorder _border(Color color, [double width = 1.0]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  /// Mensaje de error legible sin romper el flujo del formulario.
  Widget _errorBox(String message) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: FrostLoginSurface.errorRed.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: FrostLoginSurface.errorRed.withValues(alpha: 0.28),
          ),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded,
                color: FrostLoginSurface.errorRed, size: 17),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  color: FrostLoginSurface.errorRed,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    const borderTint = Color(0xFFC6D9F7);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.85)),
        boxShadow: [
          BoxShadow(
            color: FrostLoginSurface.deepNavy.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.78),
            isDense: true,
            constraints: const BoxConstraints(minHeight: 48),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            labelStyle: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: FrostLoginSurface.slateBlueGrey,
            ),
            hintStyle: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: FrostLoginSurface.slateBlueGrey.withValues(alpha: 0.60),
            ),
            floatingLabelStyle: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: FrostLoginSurface.nanoBlue,
            ),
            prefixIconColor: FrostLoginSurface.slateBlueGrey,
            suffixIconColor: FrostLoginSurface.slateBlueGrey,
            prefixIconConstraints:
                const BoxConstraints(minWidth: 42, minHeight: 42),
            border: _border(borderTint),
            enabledBorder: _border(borderTint),
            focusedBorder: _border(FrostLoginSurface.nanoBlue, 1.5),
            errorBorder:
                _border(FrostLoginSurface.errorRed.withValues(alpha: 0.75)),
            focusedErrorBorder:
                _border(FrostLoginSurface.errorRed, 1.4),
          ),
        ),
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (error != null) ...[
                Semantics(liveRegion: true, child: _errorBox(error!)),
                const SizedBox(height: 10),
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
              const SizedBox(height: 10),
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
                    padding: const EdgeInsets.symmetric(
                        horizontal: 4, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    '¿Olvidaste tu contraseña?',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: FrostLoginSurface.nanoBlue,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              FrostLoginButton(busy: busy, onPressed: onLogin),
              const SizedBox(height: 12),
              LoginSocialActions(
                busy: busy,
                onGoogle: onGoogle,
                onLocal: onLocal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
