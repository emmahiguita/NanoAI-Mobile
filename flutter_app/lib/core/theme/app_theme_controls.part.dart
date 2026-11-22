part of 'app_theme.dart';

/// Controles Material globales con profundidad 3D de relleno ([NanoLiquidButtonSurface]).
///
/// QUÉ HACE: Configura botones (Filled, Elevated, Outlined, Text), chips, inputs,
/// switches y sliders leyendo los tokens semánticos de [NanoColors].
/// CÓMO FUNCIONA: Inyecta [NanoLiquidButtonSurface] en Filled/Elevated (`filled: true`)
/// y Outlined (`filled: false`) y profundidad limpia sin bordes de color en `chipTheme`.
/// POR QUÉ: Unifica la profundidad táctil 3D en toda la app (< 200 líneas, SRP).
ThemeData _nanoThemeControls(
  ThemeData base,
  NanoColors c,
  bool isDark,
) {
  const btnTextStyle = TextStyle(
    fontFamily: 'Inter',
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
  );
  Widget buildLiquid(Set<WidgetState> states, Widget? child, {required bool filled}) =>
      NanoLiquidButtonSurface(
        colors: c,
        isDark: isDark,
        radius: 16,
        filled: filled,
        disabled: states.contains(WidgetState.disabled),
        pressed: states.contains(WidgetState.pressed),
        child: child ?? const SizedBox.shrink(),
      );
  final primaryStyle = ButtonStyle(
    backgroundColor: WidgetStatePropertyAll(c.primary),
    foregroundColor: WidgetStatePropertyAll(
      NanoPaletteBrightness.buttonForeground(c.primary, isDark),
    ),
    elevation: const WidgetStatePropertyAll(0),
    shadowColor: const WidgetStatePropertyAll(Colors.transparent),
    side: const WidgetStatePropertyAll(BorderSide.none),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    textStyle: const WidgetStatePropertyAll(btnTextStyle),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 22, vertical: 12),
    ),
    backgroundBuilder: (_, states, child) => buildLiquid(states, child, filled: true),
  );

  return base.copyWith(
    elevatedButtonTheme: ElevatedButtonThemeData(style: primaryStyle),
    filledButtonTheme: FilledButtonThemeData(style: primaryStyle),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStatePropertyAll(
          isDark ? c.onSurface.withValues(alpha: 0.90) : c.onSurface,
        ),
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(0),
        shadowColor: const WidgetStatePropertyAll(Colors.transparent),
        side: const WidgetStatePropertyAll(BorderSide.none),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        textStyle: const WidgetStatePropertyAll(btnTextStyle),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
        backgroundBuilder: (_, states, child) =>
            buildLiquid(states, child, filled: false),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: isDark ? c.surfaceVariant : c.backgroundElevated,
      selectedColor: c.primary,
      elevation: isDark ? 2.5 : 1.5,
      pressElevation: 0.5,
      shadowColor: Colors.black.withValues(alpha: isDark ? 0.35 : 0.14),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: c.onSurface,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.onSurface,
        textStyle: btnTextStyle,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.primaryContainer,
      foregroundColor: c.onPrimaryContainer,
      elevation: 3,
      shape: const RoundedRectangleBorder(borderRadius: NanoShapes.extraLarge),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? c.surfaceVariant : c.backgroundElevated,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: isDark ? Colors.transparent : c.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: isDark ? Colors.transparent : c.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: isDark
              ? c.outline.withValues(alpha: 0.65)
              : c.onSurface.withValues(alpha: 0.42),
          width: 1.2,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      labelStyle: _nanoTextTheme.bodyMedium?.copyWith(color: c.onSurfaceVariant),
      floatingLabelStyle: _nanoTextTheme.labelMedium?.copyWith(
        color: c.onSurfaceVariant,
      ),
      hintStyle: _nanoTextTheme.bodyMedium?.copyWith(
        color: c.onSurfaceVariant.withValues(alpha: 0.7),
      ),
      helperStyle: _nanoTextTheme.bodySmall?.copyWith(color: c.onSurfaceVariant),
      errorStyle: _nanoTextTheme.bodySmall?.copyWith(color: c.error),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? NanoPaletteBrightness.foreground(c.primaryContainer)
              : c.outline),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? c.primaryContainer : c.surfaceVariant),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? Colors.transparent : c.outline),
    ),
    sliderTheme: SliderThemeData(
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
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(
        NanoPaletteBrightness.foreground(c.primary),
      ),
      side: BorderSide(color: c.outline, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : c.outline,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.primary,
      linearTrackColor: c.surfaceVariant,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: c.onSurface),
    ),
  );
}
