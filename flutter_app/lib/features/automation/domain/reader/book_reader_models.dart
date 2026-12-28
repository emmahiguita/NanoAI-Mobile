/// Modelos puros de dominio para configuración visual, índice y metadatos de lectura.
///
/// **QUÉ HACE:**
/// Define presets visuales, preferencias tipográficas, entradas TOC, resultados de búsqueda
/// y metadatos estructurales del libro abierto; reexporta `book_study_models.dart`.
///
/// **POR QUÉ EXISTE:**
/// Mantiene contratos de lectura en Dart puro (< 140 líneas) libres de dependencias UI/IO.
library;

export 'book_study_models.dart';

enum BookReaderThemePreset { light, sepia, dark, amoled }

enum BookReaderFontFamily { sans, serif, mono }

/// Preferencias visuales inspiradas en Moon+ Reader y Apple Books.
final class BookReadingSettings {
  const BookReadingSettings({
    this.theme = BookReaderThemePreset.light,
    this.fontSize = 17.0,
    this.lineHeight = 1.55,
    this.horizontalPadding = 22.0,
    this.fontFamily = BookReaderFontFamily.serif,
    this.pdfReflowMode = false,
    this.immersiveMode = false,
    this.brightnessOverride,
  });

  final BookReaderThemePreset theme;
  final double fontSize;
  final double lineHeight;
  final double horizontalPadding;
  final BookReaderFontFamily fontFamily;
  final bool pdfReflowMode;
  final bool immersiveMode;
  final double? brightnessOverride;

  BookReadingSettings copyWith({
    BookReaderThemePreset? theme,
    double? fontSize,
    double? lineHeight,
    double? horizontalPadding,
    BookReaderFontFamily? fontFamily,
    bool? pdfReflowMode,
    bool? immersiveMode,
    double? brightnessOverride,
    bool clearBrightness = false,
  }) => BookReadingSettings(
    theme: theme ?? this.theme,
    fontSize: (fontSize ?? this.fontSize).clamp(13.0, 28.0),
    lineHeight: (lineHeight ?? this.lineHeight).clamp(1.2, 2.1),
    horizontalPadding: (horizontalPadding ?? this.horizontalPadding).clamp(10.0, 42.0),
    fontFamily: fontFamily ?? this.fontFamily,
    pdfReflowMode: pdfReflowMode ?? this.pdfReflowMode,
    immersiveMode: immersiveMode ?? this.immersiveMode,
    brightnessOverride: clearBrightness ? null : (brightnessOverride ?? this.brightnessOverride),
  );

  Map<String, dynamic> toJson() => {
    'theme': theme.name,
    'fontSize': fontSize,
    'lineHeight': lineHeight,
    'horizontalPadding': horizontalPadding,
    'fontFamily': fontFamily.name,
    'pdfReflowMode': pdfReflowMode,
  };

  factory BookReadingSettings.fromJson(Map<String, dynamic> json) {
    final tName = json['theme']?.toString();
    final fName = json['fontFamily']?.toString();
    return BookReadingSettings(
      theme: BookReaderThemePreset.values.firstWhere(
        (e) => e.name == tName,
        orElse: () => BookReaderThemePreset.light,
      ),
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 17.0,
      lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.55,
      horizontalPadding: (json['horizontalPadding'] as num?)?.toDouble() ?? 22.0,
      fontFamily: BookReaderFontFamily.values.firstWhere(
        (e) => e.name == fName,
        orElse: () => BookReaderFontFamily.serif,
      ),
      pdfReflowMode: json['pdfReflowMode'] == true,
    );
  }
}

/// Entrada del índice de contenidos (capítulo / sección) con página base 1.
final class BookTocEntry {
  const BookTocEntry({required this.title, required this.page, this.level = 0});
  final String title;
  final int page;
  final int level;
}

/// Coincidencia encontrada al buscar texto dentro de todo el libro.
final class BookSearchHit {
  const BookSearchHit({required this.page, required this.snippet});
  final int page;
  final String snippet;
}

/// Metadatos estructurales unificados del libro abierto.
final class BookMetadata {
  const BookMetadata({
    required this.title,
    this.author = '',
    required this.totalPages,
    this.outline = const [],
    this.isPdf = false,
  });

  final String title;
  final String author;
  final int totalPages;
  final List<BookTocEntry> outline;
  final bool isPdf;
}
