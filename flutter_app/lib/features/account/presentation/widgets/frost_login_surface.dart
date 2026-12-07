import 'package:flutter/material.dart';

/// Superficie ambiental Liquid Glass para la pantalla de inicio de sesión de Nano AI.
///
/// Qué hace: Configura el lienzo atmosférico luminoso en blanco hielo (`#F6F9FF`),
/// plata azulado (`#DDE8FA`) y resplandores galácticos en azul Nano (`#1765F5`),
/// además de inyectar el `ThemeData` semántico para todos los controles hijos.
/// Cómo se conecta: Envuelve el `Scaffold` de `LoginScreen` como nodo raíz visual.
/// Por qué toma estas decisiones: Garantiza contraste tipográfico en azul marino
/// profundo (`#091B4A`) sobre superficies esmeriladas sin depender de capturas
/// estáticas ni filtros desenfocados costosos en cada frame.
class FrostLoginSurface extends StatelessWidget {
  const FrostLoginSurface({super.key, required this.child});

  final Widget child;

  static const Color nanoBlue = Color(0xFF1765F5);
  static const Color intenseBlue = Color(0xFF0754E8);
  static const Color deepNavy = Color(0xFF091B4A);
  static const Color iceWhite = Color(0xFFF6F9FF);
  static const Color silverBlue = Color(0xFFDDE8FA);
  static const Color slateBlueGrey = Color(0xFF526890);
  static const Color errorRed = Color(0xFFD92D20);

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: nanoBlue,
      brightness: Brightness.light,
    ).copyWith(
      primary: nanoBlue,
      onPrimary: Colors.white,
      secondary: intenseBlue,
      surface: iceWhite,
      onSurface: deepNavy,
      onSurfaceVariant: slateBlueGrey,
      surfaceContainerLow: Colors.white.withValues(alpha: 0.78),
      outline: const Color(0xFFC4D7F5),
      outlineVariant: silverBlue,
      error: errorRed,
    );

    return Theme(
      data: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        fontFamily: 'Inter',
        scaffoldBackgroundColor: Colors.transparent,
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: nanoBlue,
            textStyle: const TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: iceWhite,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFEAF2FF),
                iceWhite,
                Color(0xFFE3EDFC),
                iceWhite,
              ],
              stops: [0.0, 0.34, 0.72, 1.0],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Foto de mensajería con fundido barato al color base (sin ShaderMask a pantalla completa).
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: MediaQuery.sizeOf(context).height * 0.62,
                child: IgnorePointer(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'assets/automation/messaging_ice_header.webp',
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        color: Colors.white.withValues(alpha: 0.62),
                        colorBlendMode: BlendMode.dstIn,
                        cacheWidth: (MediaQuery.sizeOf(context).width *
                                MediaQuery.devicePixelRatioOf(context))
                            .round()
                            .clamp(320, 1080),
                        filterQuality: FilterQuality.low,
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.transparent,
                              FrostLoginSurface.iceWhite,
                            ],
                            stops: [0.0, 0.58, 1.0],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Resplandor galáctico superior detrás del área de Nano Owl
              const Positioned(
                top: -70,
                left: -40,
                right: -40,
                height: 360,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0, -0.15),
                        radius: 0.78,
                        colors: [
                          Color(0x381765F5),
                          Color(0x180754E8),
                          Color(0x00F6F9FF),
                        ],
                        stops: [0.0, 0.52, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              // Reflejo frío inferior de cristal líquido
              const Positioned(
                bottom: -90,
                left: -30,
                right: -30,
                height: 280,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0, 0.4),
                        radius: 0.85,
                        colors: [
                          Color(0x241765F5),
                          Color(0x14DDE8FA),
                          Color(0x00F6F9FF),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              DefaultTextStyle(
                style: const TextStyle(
                  fontFamily: 'Inter',
                  color: deepNavy,
                  decoration: TextDecoration.none,
                ),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
