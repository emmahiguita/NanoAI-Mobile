part of 'automation_visual_theme.dart';

ThemeData _buildAutomationTheme(
  BuildContext context, {
  AutomationVisualMode mode = AutomationVisualMode.system,
}) {
  final base = Theme.of(context);
  final visual = AutomationVisual._paletteFor(context, mode);
  final scheme = base.colorScheme.copyWith(
    brightness: visual.isDark ? Brightness.dark : Brightness.light,
    primary: visual.accent,
    onPrimary: visual.onAccent,
    surface: visual.surface,
    onSurface: visual.text,
    outline: visual.outline,
    outlineVariant: visual.line,
  );
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: visual.canvas,
    extensions: [
      ...base.extensions.values.where(
        (extension) =>
            extension is! AutomationVisualTheme &&
            extension is! NanoThemeExtension,
      ),
      NanoThemeExtension.of(context).copyWith(colors: visual.resolvedColors),
      AutomationVisualTheme(palette: visual),
    ],
    textTheme: base.textTheme.copyWith(
      displayLarge: base.textTheme.displayLarge?.copyWith(color: visual.text),
      displayMedium: base.textTheme.displayMedium?.copyWith(color: visual.text),
      displaySmall: base.textTheme.displaySmall?.copyWith(color: visual.text),
      headlineLarge: base.textTheme.headlineLarge?.copyWith(color: visual.text),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(color: visual.text),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(color: visual.text),
      titleLarge: base.textTheme.titleLarge?.copyWith(color: visual.text),
      titleMedium: base.textTheme.titleMedium?.copyWith(color: visual.text),
      titleSmall: base.textTheme.titleSmall?.copyWith(color: visual.text),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(color: visual.text),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(color: visual.text),
      bodySmall: base.textTheme.bodySmall?.copyWith(color: visual.textMuted),
      labelLarge: base.textTheme.labelLarge?.copyWith(color: visual.text),
      labelMedium: base.textTheme.labelMedium?.copyWith(color: visual.textMuted),
      labelSmall: base.textTheme.labelSmall?.copyWith(color: visual.textMuted),
    ),
    dividerColor: visual.line,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: visual.inputFill,
      labelStyle: base.textTheme.bodyMedium?.copyWith(color: visual.textMuted),
      floatingLabelStyle: base.textTheme.labelMedium?.copyWith(color: visual.accent),
      hintStyle: base.textTheme.bodyMedium?.copyWith(color: visual.textMuted.withValues(alpha: 0.75)),
      helperStyle: base.textTheme.bodySmall?.copyWith(color: visual.textMuted),
      errorStyle: base.textTheme.bodySmall?.copyWith(color: visual.resolvedColors.error),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: visual.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: visual.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(
          color: visual.outline.withValues(alpha: 0.55),
          width: 1.0,
        ),
      ),
    ),
    listTileTheme: base.listTileTheme.copyWith(
      titleTextStyle: base.textTheme.titleSmall?.copyWith(color: visual.text),
      subtitleTextStyle: base.textTheme.bodySmall?.copyWith(color: visual.textMuted),
    ),
    filledButtonTheme: _automationFilledButtonTheme(base, visual),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? NanoPaletteBrightness.foreground(visual.accent)
            : (visual.isDark ? Colors.white70 : visual.textMuted),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? visual.accent : visual.line,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : visual.outline,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected)
              ? visual.accent
              : visual.textMuted,
          fontSize: 9.5,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          letterSpacing: -0.25,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? visual.accent
              : visual.textMuted,
          size: 23,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: visual.surface,
      surfaceTintColor: Colors.transparent,
    ),
  );
}

@immutable
class AutomationVisualPalette {
  const AutomationVisualPalette({
    required this.resolvedColors,
    required this.isDark,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.canvas,
    required this.surface,
    required this.inputFill,
    required this.text,
    required this.textMuted,
    required this.line,
    required this.outline,
    required this.cardStart,
    required this.cardEnd,
    required this.cardBorder,
    required this.shadow,
    required this.shadowSoft,
    required this.success,
  });

  final NanoColors resolvedColors;
  final bool isDark;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color canvas;
  final Color surface;
  final Color inputFill;
  final Color text;
  final Color textMuted;
  final Color line;
  final Color outline;
  final Color cardStart;
  final Color cardEnd;
  final Color cardBorder;
  final Color shadow;
  final Color shadowSoft;
  final Color success;

  AutomationVisualPalette lerp(AutomationVisualPalette other, double t) =>
      AutomationVisualPalette(
        resolvedColors:
            (NanoThemeExtension(
                      colors: resolvedColors,
                    ).lerp(NanoThemeExtension(colors: other.resolvedColors), t)
                    as NanoThemeExtension)
                .colors,
        isDark: t < 0.5 ? isDark : other.isDark,
        accent: Color.lerp(accent, other.accent, t)!,
        onAccent: Color.lerp(onAccent, other.onAccent, t)!,
        accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
        canvas: Color.lerp(canvas, other.canvas, t)!,
        surface: Color.lerp(surface, other.surface, t)!,
        inputFill: Color.lerp(inputFill, other.inputFill, t)!,
        text: Color.lerp(text, other.text, t)!,
        textMuted: Color.lerp(textMuted, other.textMuted, t)!,
        line: Color.lerp(line, other.line, t)!,
        outline: Color.lerp(outline, other.outline, t)!,
        cardStart: Color.lerp(cardStart, other.cardStart, t)!,
        cardEnd: Color.lerp(cardEnd, other.cardEnd, t)!,
        cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
        shadow: Color.lerp(shadow, other.shadow, t)!,
        shadowSoft: Color.lerp(shadowSoft, other.shadowSoft, t)!,
        success: Color.lerp(success, other.success, t)!,
      );
}
