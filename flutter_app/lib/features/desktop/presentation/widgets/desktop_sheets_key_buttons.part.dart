part of 'desktop_sheets.dart';

/// Botones y chips especializados para la hoja de teclado de escritorio Linux.
///
/// Proporciona componentes con soporte de haptic feedback, contraste semántico
/// y adaptación dinámica a los tokens de color activos en Nano.

/// Botón con estado para modificadores sticky (Ctrl, Alt, Shift, Super).
Widget _modBtn(
  String label,
  bool active,
  VoidCallback onTap,
  NanoColors colors,
) {
  final accent = colors.chromeActive;
  return Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active
                ? accent.withValues(alpha: 0.25)
                : colors.borderSecondaryColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active
                  ? accent
                  : colors.borderSecondaryColor.withValues(alpha: 0.25),
              width: active ? 1.4 : 0.8,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: active ? accent : colors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Botón accesible para teclas individuales de edición y navegación.
Widget _keyBtn(String label, VoidCallback onTap, NanoColors colors) {
  return ElevatedButton(
    onPressed: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    style: ElevatedButton.styleFrom(
      backgroundColor: colors.borderSecondaryColor.withValues(alpha: 0.10),
      foregroundColor: colors.textPrimary,
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: colors.borderSecondaryColor.withValues(alpha: 0.20),
        ),
      ),
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

/// Botón tonal de alto contraste para combinaciones de teclas frecuentes.
Widget _comboBtn(String label, VoidCallback onTap, NanoColors colors) {
  return FilledButton.tonal(
    onPressed: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    style: FilledButton.styleFrom(
      backgroundColor: colors.accentSky.withValues(alpha: 0.15),
      foregroundColor: colors.textPrimary,
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colors.accentSky.withValues(alpha: 0.30)),
      ),
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
    ),
  );
}
