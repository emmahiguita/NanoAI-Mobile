part of 'app_theme.dart';

/// Controles Material que leen la misma paleta y brillo global.
///
/// - QUÉ HACE: Configura los temas de botones (Filled, Elevated, Outlined, Text),
///   campos de entrada (InputDecoration), switches y sliders.
/// - CÓMO FUNCIONA: Asigna tokens semánticos de [NanoColors] con alto contraste
///   WCAG AA (>= 4.5:1). En modo claro, los botones de acción principal usan fondo
///   sólido `c.primary` y texto blanco nítido `c.onAccent`, eliminando el efecto
///   lavado y asegurando legibilidad total en pantallas de alta luminosidad.
/// - POR QUÉ: Resuelve la deuda técnica de baja legibilidad en modo claro y
///   reemplaza estilos translúcidos "vibecoder" por Material 3 Expressive e iOS nativo.
ThemeData _nanoThemeControls(
  ThemeData base,
  NanoColors c,
  bool isDark,
) => base.copyWith(
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: c.primary,
      foregroundColor: NanoPaletteBrightness.buttonForeground(c.primary, isDark),
      elevation: 0,
      shadowColor: Colors.transparent,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
    ).copyWith(
      backgroundBuilder: (_, states, child) => NanoLiquidButtonSurface(
        colors: c,
        isDark: isDark,
        radius: 16,
        disabled: states.contains(WidgetState.disabled),
        pressed: states.contains(WidgetState.pressed),
        child: child ?? const SizedBox.shrink(),
      ),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: c.primary,
      foregroundColor: NanoPaletteBrightness.buttonForeground(c.primary, isDark),
      disabledForegroundColor: NanoPaletteBrightness.buttonForeground(c.primary, isDark).withValues(alpha: 0.78),
      elevation: 0,
      shadowColor: Colors.transparent,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
    ).copyWith(
      backgroundBuilder: (_, states, child) => NanoLiquidButtonSurface(
        colors: c,
        isDark: isDark,
        radius: 16,
        disabled: states.contains(WidgetState.disabled),
        pressed: states.contains(WidgetState.pressed),
        child: child ?? const SizedBox.shrink(),
      ),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: isDark ? c.onSurface.withValues(alpha: 0.85) : c.onSurface,
      side: BorderSide(
        color: isDark ? c.outlineVariant.withValues(alpha: 0.45) : c.outline,
        width: 1.0,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: c.onSurface,
      textStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    ),
  ),
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: c.primaryContainer,
    foregroundColor: c.onPrimaryContainer,
    elevation: 3,
    shape: const RoundedRectangleBorder(
      borderRadius: NanoShapes.extraLarge, // Large organic corner
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    // Estándar Material 3 Text Fields: superficie legible, foco claro y estados de error.
    filled: true,
    fillColor: isDark ? c.surfaceVariant : c.backgroundElevated,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: isDark ? c.outlineVariant : c.outline),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: isDark ? c.outlineVariant : c.outline),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: isDark
            ? c.primary.withValues(alpha: 0.85)
            : c.primary,
        width: 1.8,
      ),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c.error, width: 1.2),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c.error, width: 2.0),
    ),
    prefixIconColor: c.onSurfaceVariant,
    suffixIconColor: c.onSurfaceVariant,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    labelStyle: _nanoTextTheme.bodyMedium?.copyWith(color: c.onSurfaceVariant),
    floatingLabelStyle: _nanoTextTheme.labelMedium?.copyWith(color: c.primary),
    hintStyle: _nanoTextTheme.bodyMedium?.copyWith(
      color: c.onSurfaceVariant.withValues(alpha: 0.72),
    ),
    helperStyle: _nanoTextTheme.bodySmall?.copyWith(color: c.onSurfaceVariant),
    errorStyle: _nanoTextTheme.bodySmall?.copyWith(color: c.error),
  ),
  switchTheme: SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) {
        return NanoPaletteBrightness.foreground(c.primaryContainer);
      }
      return c.outline;
    }),
    trackColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return c.primaryContainer;
      return c.surfaceVariant;
    }),
    trackOutlineColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return Colors.transparent;
      return c.outline;
    }),
  ),
  sliderTheme: SliderThemeData(
    // Evita que Slider con `label:` invoque Overlay.of() en ramas sin Overlay.
    showValueIndicator: ShowValueIndicator.never,
    activeTrackColor: c.primary,
    inactiveTrackColor: c.surfaceVariant,
    thumbColor: c.primary,
    overlayColor: c.primary.withValues(alpha: 0.1),
  ),
  textSelectionTheme: TextSelectionThemeData(
    cursorColor: c.primary,
    selectionColor: c.primary.withValues(alpha: 0.25),
    selectionHandleColor: c.primary,
  ),
  checkboxTheme: CheckboxThemeData(
    fillColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return c.primary;
      return Colors.transparent;
    }),
    checkColor: WidgetStatePropertyAll(
      NanoPaletteBrightness.foreground(c.primary),
    ),
    side: BorderSide(color: c.outline, width: 1.5),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
  ),
  radioTheme: RadioThemeData(
    fillColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.selected)) return c.primary;
      return c.outline;
    }),
  ),
  progressIndicatorTheme: ProgressIndicatorThemeData(
    color: c.primary,
    linearTrackColor: c.surfaceVariant,
  ),
  iconButtonTheme: IconButtonThemeData(
    style: IconButton.styleFrom(foregroundColor: c.onSurface),
  ),
);
