import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'design_tokens.dart';

/// Envoltorio raíz de tipografía, contraste y escalado seguro para toda la app.
///
/// - QUÉ HACE: Inyecta [DefaultTextStyle], [IconTheme] y un [TextScaler] acotado
///   sobre el árbol completo de `MaterialApp.router`, incluyendo `Overlay`,
///   diálogos, hojas modales y superficies flotantes.
/// - CÓMO FUNCIONA: Lee [NanoThemeExtension.of(context)] y aplica `Inter` con
///   color `c.onSurface` y sin subrayados accidentales (`TextDecoration.none`),
///   acotando `MediaQuery.textScaler` al rango `[0.85, 1.25]`.
/// - POR QUÉ: Evita textos ilegibles en Modo Claro, fallbacks a fuentes del
///   sistema y desbordamientos por escalas de fuente extremas sin tocar cada vista.
class NanoUniversalTextScope extends StatelessWidget {
  const NanoUniversalTextScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final baseStyle = Theme.of(context).textTheme.bodyMedium;

    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    return DefaultTextStyle.merge(
      style: (baseStyle ?? const TextStyle()).copyWith(
        fontFamily: isIos ? null : 'Inter',
        color: colors.onSurface,
        decoration: TextDecoration.none,
      ),
      child: IconTheme.merge(
        data: IconThemeData(color: colors.onSurface),
        child: _ClampedTextScaleScope(child: child),
      ),
    );
  }
}

/// Acota la escala tipográfica sin suscribir la raíz a cambios de `viewInsets` del teclado.
class _ClampedTextScaleScope extends StatelessWidget {
  const _ClampedTextScaleScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final clamped = scaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.25);
    if (clamped == scaler) return child;
    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 0.85,
      maxScaleFactor: 1.25,
      child: child,
    );
  }
}
