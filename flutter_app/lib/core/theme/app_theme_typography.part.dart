part of 'app_theme.dart';

/// Tipografía local compartida, sin descargas ni colores por módulo.
/// Inter desde ASSETS locales (offline-first). No usa GoogleFonts: con
/// allowRuntimeFetching=false, cualquier fuente no cacheada lanzaba
/// excepción y CRASHEABA el arranque. 'Inter' se registra en pubspec fonts.
const _nanoTextTheme = TextTheme(
  displayLarge: TextStyle(
    fontFamily: 'Inter',
    fontSize: 32,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.5,
    height: 38 / 32,
  ),
  displayMedium: TextStyle(
    fontFamily: 'Inter',
    fontSize: 28,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.4,
    height: 34 / 28,
  ),
  displaySmall: TextStyle(
    fontFamily: 'Inter',
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    height: 30 / 24,
  ),
  headlineLarge: TextStyle(
    fontFamily: 'Inter',
    fontSize: 28,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.3,
    height: 34 / 28,
  ),
  headlineMedium: TextStyle(
    fontFamily: 'Inter',
    fontSize: 24,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.25,
    height: 30 / 24,
  ),
  headlineSmall: TextStyle(
    fontFamily: 'Inter',
    fontSize: 20,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 26 / 20,
  ),
  titleLarge: TextStyle(
    fontFamily: 'Inter',
    fontSize: 20,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.2,
    height: 26 / 20,
  ),
  titleMedium: TextStyle(
    fontFamily: 'Inter',
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    height: 22 / 16,
  ),
  titleSmall: TextStyle(
    fontFamily: 'Inter',
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.0,
    height: 20 / 14,
  ),
  bodyLarge: TextStyle(
    fontFamily: 'Inter',
    fontSize: 16,
    fontWeight: FontWeight.normal,
    height: 24 / 16,
  ),
  bodyMedium: TextStyle(
    fontFamily: 'Inter',
    fontSize: 14,
    fontWeight: FontWeight.normal,
    height: 20 / 14,
  ),
  bodySmall: TextStyle(
    fontFamily: 'Inter',
    fontSize: 12,
    fontWeight: FontWeight.normal,
    height: 16 / 12,
  ),
  labelLarge: TextStyle(
    fontFamily: 'Inter',
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
    height: 20 / 14,
  ),
  labelMedium: TextStyle(
    fontFamily: 'Inter',
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.15,
    height: 16 / 12,
  ),
  labelSmall: TextStyle(
    fontFamily: 'Inter',
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.2,
    height: 14 / 11,
  ),
);

/// Construye el [TextTheme] completo para una paleta [NanoColors], garantizando
/// jerarquía semántica entre texto primario (`onSurface`) y secundario
/// (`onSurfaceVariant`) en los 15 roles Material 3 sin dejar estilos huérfanos.
TextTheme _buildNanoTextTheme(NanoColors c) => _nanoTextTheme.copyWith(
  displayLarge: _nanoTextTheme.displayLarge?.copyWith(color: c.onSurface),
  displayMedium: _nanoTextTheme.displayMedium?.copyWith(color: c.onSurface),
  displaySmall: _nanoTextTheme.displaySmall?.copyWith(color: c.onSurface),
  headlineLarge: _nanoTextTheme.headlineLarge?.copyWith(
    color: c.onSurface,
    fontWeight: FontWeight.bold,
  ),
  headlineMedium: _nanoTextTheme.headlineMedium?.copyWith(
    color: c.onSurface,
    fontWeight: FontWeight.w600,
  ),
  headlineSmall: _nanoTextTheme.headlineSmall?.copyWith(
    color: c.onSurface,
    fontWeight: FontWeight.w600,
  ),
  titleLarge: _nanoTextTheme.titleLarge?.copyWith(
    color: c.onSurface,
    fontWeight: FontWeight.bold,
  ),
  titleMedium: _nanoTextTheme.titleMedium?.copyWith(
    color: c.onSurface,
    fontWeight: FontWeight.w600,
  ),
  titleSmall: _nanoTextTheme.titleSmall?.copyWith(
    color: c.onSurface,
    fontWeight: FontWeight.w600,
  ),
  bodyLarge: _nanoTextTheme.bodyLarge?.copyWith(
    color: c.onSurface,
    fontWeight: FontWeight.w500,
  ),
  bodyMedium: _nanoTextTheme.bodyMedium?.copyWith(
    color: c.onSurface,
    fontWeight: FontWeight.w500,
  ),
  bodySmall: _nanoTextTheme.bodySmall?.copyWith(
    color: c.onSurfaceVariant,
    fontWeight: FontWeight.w500,
  ),
  labelLarge: _nanoTextTheme.labelLarge?.copyWith(
    color: c.onSurface,
    fontWeight: FontWeight.w600,
  ),
  labelMedium: _nanoTextTheme.labelMedium?.copyWith(
    color: c.onSurfaceVariant,
    fontWeight: FontWeight.w500,
  ),
  labelSmall: _nanoTextTheme.labelSmall?.copyWith(
    color: c.onSurfaceVariant,
    fontWeight: FontWeight.w500,
  ),
);
