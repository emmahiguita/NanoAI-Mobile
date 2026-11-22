import 'package:flutter/material.dart';
import 'frost_login_surface.dart';

/// Botón principal de inicio de sesión con gradiente azul Nano (`#1765F5` → `#0754E8`).
///
/// Qué hace: Ejecuta la acción primaria del formulario mostrando estado de carga
/// y bloqueando toques repetidos mientras `busy` es verdadero.
/// Cómo se conecta: Es utilizado por `LoginAccessForm` para enviar las credenciales.
/// Por qué toma estas decisiones: Aplica un gradiente discreto con sombra natural
/// azulada y borde luminoso sutil acorde al lenguaje Liquid Glass oficial.
class FrostLoginButton extends StatelessWidget {
  const FrostLoginButton({
    super.key,
    required this.busy,
    required this.onPressed,
  });

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(16);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: busy
              ? [
                  FrostLoginSurface.nanoBlue.withValues(alpha: 0.55),
                  FrostLoginSurface.intenseBlue.withValues(alpha: 0.55),
                ]
              : const [
                  FrostLoginSurface.nanoBlue,
                  FrostLoginSurface.intenseBlue,
                ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1.0,
        ),
        boxShadow: busy
            ? const []
            : [
                BoxShadow(
                  color: FrostLoginSurface.nanoBlue.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ],
      ),
      child: SizedBox(
        height: 52,
        width: double.infinity,
        child: FilledButton(
          onPressed: busy ? null : onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white.withValues(alpha: 0.8),
            shadowColor: Colors.transparent,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: borderRadius),
            padding: const EdgeInsets.symmetric(horizontal: 20),
          ),
          child: busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Iniciar sesión',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                        color: Colors.white,
                        letterSpacing: -0.2,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 19,
                      color: Colors.white,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
