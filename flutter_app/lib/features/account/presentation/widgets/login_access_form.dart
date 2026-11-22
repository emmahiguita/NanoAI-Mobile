import 'package:flutter/material.dart';
import 'frost_login_button.dart';
import 'frost_login_surface.dart';
import 'login_social_actions.dart';
import 'nano_glass_field.dart';

/// Formulario principal de acceso con estética Liquid Glass sobre blanco hielo.
///
/// Qué hace: Gestiona los campos de correo y contraseña, el enlace de recuperación,
/// el botón de inicio de sesión y las acciones alternativas en una única superficie
/// translúcida esmerilada sin anidar tarjetas dentro de tarjetas.
/// Cómo se conecta: Recibe controladores y callbacks desde `LoginScreen`.
/// Por qué toma estas decisiones: Aplica bordes finos azulados (`#C6D9F7`),
/// texto en azul marino profundo (`#091B4A`) y foco en azul Nano (`#1765F5`).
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

  static OutlineInputBorder _fieldBorder(Color color, [double width = 1.0]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    const borderTint = Color(0xFFC6D9F7);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.64),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.92),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: FrostLoginSurface.deepNavy.withValues(alpha: 0.06),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: FrostLoginSurface.nanoBlue.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.84),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            labelStyle: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: FrostLoginSurface.slateBlueGrey,
            ),
            hintStyle: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              color: FrostLoginSurface.slateBlueGrey.withValues(alpha: 0.65),
            ),
            floatingLabelStyle: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: FrostLoginSurface.nanoBlue,
            ),
            prefixIconColor: FrostLoginSurface.slateBlueGrey,
            suffixIconColor: FrostLoginSurface.slateBlueGrey,
            prefixIconConstraints: const BoxConstraints(minWidth: 46),
            border: _fieldBorder(borderTint),
            enabledBorder: _fieldBorder(borderTint),
            focusedBorder: _fieldBorder(FrostLoginSurface.nanoBlue, 1.5),
            errorBorder: _fieldBorder(FrostLoginSurface.errorRed.withValues(alpha: 0.75)),
            focusedErrorBorder: _fieldBorder(FrostLoginSurface.errorRed, 1.4),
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
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: FrostLoginSurface.errorRed.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: FrostLoginSurface.errorRed.withValues(alpha: 0.30),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: FrostLoginSurface.errorRed,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            error!,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              color: FrostLoginSurface.errorRed,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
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
              const SizedBox(height: 16),
              LoginSocialActions(busy: busy, onGoogle: onGoogle, onLocal: onLocal),
            ],
          ),
        ),
      ),
    );
  }
}
