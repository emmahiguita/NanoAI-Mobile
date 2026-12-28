import 'package:flutter/material.dart';
import '../../domain/reader/book_reader_models.dart';

/// Paleta editorial del lector inspirada en Moon+ Reader, Apple Books y ReadEra.
///
/// **QUÉ HACE:**
/// Define fondo, superficie de barras, color de tinta principal, texto secundario
/// y acento de subrayado para cada preset (`light`, `sepia`, `dark`, `amoled`).
///
/// **POR QUÉ EXISTE:**
/// Garantiza contraste cómodo en lectura prolongada y modo noche real sin modificar
/// el tema global de la app (< 80 líneas).
final class BookReaderPalette {
  const BookReaderPalette({
    required this.background,
    required this.barSurface,
    required this.ink,
    required this.inkMuted,
    required this.accent,
    required this.highlightFill,
    required this.brightness,
    required this.invertPdf,
  });

  final Color background;
  final Color barSurface;
  final Color ink;
  final Color inkMuted;
  final Color accent;
  final Color highlightFill;
  final Brightness brightness;
  final bool invertPdf;

  static BookReaderPalette of(BookReaderThemePreset preset) => switch (preset) {
    BookReaderThemePreset.light => const BookReaderPalette(
      background: Color(0xFFFAFAFA),
      barSurface: Color(0xFFF1F5F9),
      ink: Color(0xFF0F172A),
      inkMuted: Color(0xFF475569),
      accent: Color(0xFF2563EB),
      highlightFill: Color(0x33FACC15),
      brightness: Brightness.light,
      invertPdf: false,
    ),
    BookReaderThemePreset.sepia => const BookReaderPalette(
      background: Color(0xFFF4ECD8),
      barSurface: Color(0xFFEBE0C6),
      ink: Color(0xFF3E2E1E),
      inkMuted: Color(0xFF6B5744),
      accent: Color(0xFF9A5B25),
      highlightFill: Color(0x33D97706),
      brightness: Brightness.light,
      invertPdf: false,
    ),
    BookReaderThemePreset.dark => const BookReaderPalette(
      background: Color(0xFF181A20),
      barSurface: Color(0xFF22252D),
      ink: Color(0xFFE2E8F0),
      inkMuted: Color(0xFF94A3B8),
      accent: Color(0xFF60A5FA),
      highlightFill: Color(0x3338BDF8),
      brightness: Brightness.dark,
      invertPdf: true,
    ),
    BookReaderThemePreset.amoled => const BookReaderPalette(
      background: Color(0xFF000000),
      barSurface: Color(0xFF111318),
      ink: Color(0xFFD6DCE5),
      inkMuted: Color(0xFF8391A4),
      accent: Color(0xFF38BDF8),
      highlightFill: Color(0x3338BDF8),
      brightness: Brightness.dark,
      invertPdf: true,
    ),
  };

  static String? fontFamilyName(BookReaderFontFamily family) => switch (family) {
    BookReaderFontFamily.sans => 'Inter',
    BookReaderFontFamily.serif => 'serif',
    BookReaderFontFamily.mono => 'JetBrainsMono',
  };
}
