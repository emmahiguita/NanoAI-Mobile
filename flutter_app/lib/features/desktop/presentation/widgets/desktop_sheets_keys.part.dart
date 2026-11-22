part of 'desktop_sheets.dart';

/// Hoja de teclado PC y atajos para el escritorio remoto Linux.
///
/// Permite enviar teclas modificadoras con estado persistente (sticky),
/// teclas de navegación y combinaciones frecuentes hacia la sesión X11.
class _PCKeysSheetContent extends StatelessWidget {
  final NanoColors colors;
  final ValueChanged<int> onQuickKey;
  final ValueChanged<List<int>> onCombo;
  final bool ctrlSticky;
  final bool altSticky;
  final bool shiftSticky;
  final bool superSticky;
  final VoidCallback onToggleCtrl;
  final VoidCallback onToggleAlt;
  final VoidCallback onToggleShift;
  final VoidCallback onToggleSuper;

  const _PCKeysSheetContent({
    required this.colors,
    required this.onQuickKey,
    required this.onCombo,
    required this.ctrlSticky,
    required this.altSticky,
    required this.shiftSticky,
    required this.superSticky,
    required this.onToggleCtrl,
    required this.onToggleAlt,
    required this.onToggleShift,
    required this.onToggleSuper,
  });

  @override
  Widget build(BuildContext context) {
    return _SheetContainer(
      colors: colors,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SheetHeader(
            title: 'Teclas PC & Atajos',
            icon: Icons.keyboard_rounded,
            colors: colors,
          ),
          const SizedBox(height: 14),
          Text(
            'Modificadores (Sticky)',
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _modBtn('Ctrl', ctrlSticky, onToggleCtrl, colors),
              _modBtn('Alt', altSticky, onToggleAlt, colors),
              _modBtn('Shift', shiftSticky, onToggleShift, colors),
              _modBtn('Super / Win', superSticky, onToggleSuper, colors),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Navegación & Edición',
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _keyBtn('Esc', () => onQuickKey(0xFF1B), colors),
              _keyBtn('Tab', () => onQuickKey(0xFF09), colors),
              _keyBtn('Return', () => onQuickKey(0xFF0D), colors),
              _keyBtn('Space', () => onQuickKey(0x20), colors),
              _keyBtn('Delete', () => onQuickKey(0xFFFF), colors),
              _keyBtn('Home', () => onQuickKey(0xFF50), colors),
              _keyBtn('End', () => onQuickKey(0xFF57), colors),
              _keyBtn('PgUp', () => onQuickKey(0xFF55), colors),
              _keyBtn('PgDn', () => onQuickKey(0xFF56), colors),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Atajos Frecuentes',
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _comboBtn('Ctrl+C', () => onCombo([0xFFE3, 0x63]), colors),
              _comboBtn('Ctrl+V', () => onCombo([0xFFE3, 0x76]), colors),
              _comboBtn('Ctrl+X', () => onCombo([0xFFE3, 0x78]), colors),
              _comboBtn('Ctrl+Z', () => onCombo([0xFFE3, 0x7A]), colors),
              _comboBtn('Alt+Tab', () => onCombo([0xFFE9, 0xFF09]), colors),
              _comboBtn(
                'Ctrl+Alt+T (Terminal)',
                () => onCombo([0xFFE3, 0xFFE9, 0x74]),
                colors,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
