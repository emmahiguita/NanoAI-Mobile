part of 'book_reader_appearance_sheet.dart';

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({required this.preset, required this.selected, required this.onTap});
  final BookReaderThemePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = BookReaderPalette.of(preset);
    final label = switch (preset) {
      BookReaderThemePreset.light => 'Claro',
      BookReaderThemePreset.sepia => 'Sepia',
      BookReaderThemePreset.dark => 'Oscuro',
      BookReaderThemePreset.amoled => 'AMOLED',
    };
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? p.accent : p.inkMuted.withValues(alpha: 0.35),
                width: selected ? 2.2 : 1,
              ),
            ),
            child: Text('Aa', style: TextStyle(color: p.ink, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: p.inkMuted, fontSize: 11)),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.palette,
    required this.onChanged,
  });

  final String label;
  final double value, min, max;
  final BookReaderPalette palette;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 128,
        child: Text(label, style: TextStyle(color: palette.inkMuted, fontSize: 12)),
      ),
      Expanded(
        child: Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          activeColor: palette.accent,
          onChanged: onChanged,
        ),
      ),
    ],
  );
}

class _FontFamilySelector extends StatelessWidget {
  const _FontFamilySelector({
    required this.selected,
    required this.palette,
    required this.onSelect,
  });

  final BookReaderFontFamily selected;
  final BookReaderPalette palette;
  final ValueChanged<BookReaderFontFamily> onSelect;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final f in BookReaderFontFamily.values)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: selected == f ? palette.accent : palette.ink,
                side: BorderSide(
                  color: selected == f
                      ? palette.accent
                      : palette.inkMuted.withValues(alpha: 0.35),
                ),
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onPressed: () => onSelect(f),
              child: Text(switch (f) {
                BookReaderFontFamily.serif => 'Serif',
                BookReaderFontFamily.sans => 'Sans',
                BookReaderFontFamily.mono => 'Mono',
              }),
            ),
          ),
        ),
    ],
  );
}
