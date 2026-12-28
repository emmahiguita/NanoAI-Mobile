import 'package:flutter/material.dart';
import '../../domain/reader/book_reader_models.dart';
import 'book_reader_theme_palette.dart';

part 'book_reader_appearance_controls.part.dart';

/// Hoja flotante de apariencia y confort visual estilo Moon+ Reader y Apple Books.
///
/// **QUÉ HACE:**
/// Alterna en vivo temas Claro, Sepia, Oscuro y AMOLED; fuente tipográfica,
/// tamaño de letra, interlineado, márgenes, brillo y modo Reflow en PDFs (< 160 líneas).
class BookReaderAppearanceSheet extends StatelessWidget {
  const BookReaderAppearanceSheet({
    super.key,
    required this.settings,
    required this.isPdf,
    required this.onChanged,
  });

  final BookReadingSettings settings;
  final bool isPdf;
  final ValueChanged<BookReadingSettings> onChanged;

  static Future<void> show(
    BuildContext context, {
    required BookReadingSettings settings,
    required bool isPdf,
    required ValueChanged<BookReadingSettings> onChanged,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BookReaderAppearanceSheet(
      settings: settings,
      isPdf: isPdf,
      onChanged: onChanged,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return StatefulBuilder(
      builder: (context, setModalState) {
        final s = settings;
        final p = BookReaderPalette.of(s.theme);
        void applyAndClose(BookReadingSettings next) {
          onChanged(next);
          Navigator.pop(context);
        }

        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            decoration: BoxDecoration(
              color: p.barSurface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.inkMuted.withValues(alpha: 0.22)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text('Vista de lectura', style: TextStyle(color: p.ink, fontSize: 16, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Cerrar',
                        icon: Icon(Icons.close_rounded, color: p.inkMuted),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final preset in BookReaderThemePreset.values)
                        _ThemeChip(
                          preset: preset,
                          selected: s.theme == preset,
                          onTap: () => applyAndClose(s.copyWith(theme: preset)),
                        ),
                    ],
                  ),
                  if (isPdf) ...[
                    const SizedBox(height: 10),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Modo Texto fluido (Reflow)', style: TextStyle(color: p.ink, fontSize: 13.5, fontWeight: FontWeight.w600)),
                      subtitle: Text('Adapta el texto del PDF al tamaño de letra', style: TextStyle(color: p.inkMuted, fontSize: 11.5)),
                      value: s.pdfReflowMode,
                      onChanged: (v) => applyAndClose(s.copyWith(pdfReflowMode: v)),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (!isPdf || s.pdfReflowMode) ...[
                    _FontFamilySelector(
                      selected: s.fontFamily,
                      palette: p,
                      onSelect: (f) => applyAndClose(s.copyWith(fontFamily: f)),
                    ),
                    _SliderRow(
                      label: 'Tamaño (${s.fontSize.round()} pt)',
                      value: s.fontSize,
                      min: 13,
                      max: 28,
                      palette: p,
                      onChanged: (v) { setModalState(() {}); onChanged(s.copyWith(fontSize: v)); },
                    ),
                    _SliderRow(
                      label: 'Interlineado (${s.lineHeight.toStringAsFixed(2)})',
                      value: s.lineHeight,
                      min: 1.2,
                      max: 2.1,
                      palette: p,
                      onChanged: (v) { setModalState(() {}); onChanged(s.copyWith(lineHeight: v)); },
                    ),
                    _SliderRow(
                      label: 'Márgenes (${s.horizontalPadding.round()} dp)',
                      value: s.horizontalPadding,
                      min: 10,
                      max: 42,
                      palette: p,
                      onChanged: (v) { setModalState(() {}); onChanged(s.copyWith(horizontalPadding: v)); },
                    ),
                  ],
                  _SliderRow(
                    label: 'Atenuar brillo (${((s.brightnessOverride ?? 1.0) * 100).round()}%)',
                    value: s.brightnessOverride ?? 1.0,
                    min: 0.35,
                    max: 1.0,
                    palette: p,
                    onChanged: (v) { setModalState(() {}); onChanged(s.copyWith(brightnessOverride: v)); },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
