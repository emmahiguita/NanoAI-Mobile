part of 'app_theme.dart';

/// Superficies y ventanas: colores semánticos sin un segundo tema.
ThemeData _nanoThemeSurfaces(ThemeData base, NanoColors c, bool isDark) =>
    base.copyWith(
      cardTheme: CardThemeData(
        elevation: 0,
        color: isDark ? c.surface : c.backgroundElevated,
        surfaceTintColor: isDark ? Colors.transparent : c.primary,
        shape: RoundedRectangleBorder(
          borderRadius: NanoShapes.large,
          side: BorderSide(
            color: isDark
                ? c.outlineVariant.withValues(alpha: 0.35)
                : c.outline,
            width: 1,
          ),
        ),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 3,
        backgroundColor: isDark ? c.background : c.backgroundElevated,
        surfaceTintColor: isDark ? Colors.transparent : c.primary,
        titleTextStyle: _nanoTextTheme.titleMedium?.copyWith(
          color: c.onSurface,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: IconThemeData(color: c.onSurface),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark
            ? c.surfaceVariant.withValues(alpha: 0.5)
            : c.backgroundElevated,
        indicatorColor: c.primaryContainer,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: c.primary);
          }
          return IconThemeData(color: c.onSurfaceVariant);
        }),
      ),
      dividerTheme: DividerThemeData(
        color: c.outlineVariant.withValues(alpha: 0.5),
        thickness: 1,
        space: 0,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.onSurfaceVariant,
        textColor: c.onSurface,
        tileColor: Colors.transparent,
        selectedTileColor: c.primaryContainer.withValues(alpha: 0.35),
        selectedColor: c.onSurface,
        titleTextStyle: _nanoTextTheme.titleSmall?.copyWith(color: c.onSurface),
        subtitleTextStyle: _nanoTextTheme.bodySmall?.copyWith(
          color: c.onSurfaceVariant,
        ),
        leadingAndTrailingTextStyle: _nanoTextTheme.labelMedium?.copyWith(
          color: c.onSurfaceVariant,
        ),
        shape: const RoundedRectangleBorder(borderRadius: NanoShapes.medium),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? c.surfaceVariant : c.glassSurface,
        selectedColor: c.primaryContainer,
        labelStyle: _nanoTextTheme.labelMedium?.copyWith(
          color: c.onSurface,
          fontWeight: FontWeight.w600,
        ),
        side: BorderSide(
          color: isDark ? c.glassBorder : c.outline,
        ),
        shape: const StadiumBorder(),
      ),
      // Tokens oficiales Material 3 Snackbar (m3.material.io/components/snackbar/specs):
      // inverseSurface, onInverseSurface, inversePrimary, radio extra-small (4dp),
      // elevación nivel 3 (6dp) y tipografía Body Medium (14sp Regular).
      snackBarTheme: SnackBarThemeData(
        backgroundColor: base.colorScheme.inverseSurface,
        contentTextStyle: _nanoTextTheme.bodyMedium?.copyWith(
          color: base.colorScheme.onInverseSurface,
          fontWeight: FontWeight.w400,
          letterSpacing: 0.25,
        ),
        actionTextColor: base.colorScheme.inversePrimary,
        disabledActionTextColor: base.colorScheme.onInverseSurface.withValues(
          alpha: 0.38,
        ),
        closeIconColor: base.colorScheme.onInverseSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        dismissDirection: DismissDirection.horizontal,
        actionOverflowThreshold: 0.25,
        elevation: 6,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? c.surface : c.backgroundElevated,
        surfaceTintColor: isDark ? Colors.transparent : c.primary,
        shape: RoundedRectangleBorder(
          borderRadius: NanoShapes.large,
          side: BorderSide(color: isDark ? Colors.transparent : c.outline),
        ),
        elevation: 4,
        titleTextStyle: _nanoTextTheme.headlineSmall?.copyWith(
          color: c.onSurface,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: _nanoTextTheme.bodyMedium?.copyWith(
          color: c.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? c.surface : c.backgroundElevated,
        surfaceTintColor: isDark ? Colors.transparent : c.primary,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(32),
          ), // Very organic top corners
          side: BorderSide(color: isDark ? Colors.transparent : c.outline),
        ),
        elevation: 2,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.primary,
        unselectedLabelColor: c.onSurfaceVariant,
        indicatorColor: c.primary,
        dividerColor: c.outlineVariant.withValues(alpha: 0.4),
        labelStyle: _nanoTextTheme.labelLarge,
        unselectedLabelStyle: _nanoTextTheme.labelMedium,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isDark ? c.surface : c.backgroundElevated,
        surfaceTintColor: Colors.transparent,
        textStyle: _nanoTextTheme.bodyMedium?.copyWith(color: c.onSurface),
        shape: RoundedRectangleBorder(
          borderRadius: NanoShapes.medium,
          side: BorderSide(color: isDark ? c.glassBorder : c.outline),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: _nanoTextTheme.bodyMedium?.copyWith(color: c.onSurface),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(
            isDark ? c.surface : c.backgroundElevated,
          ),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 500),
        showDuration: const Duration(seconds: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        margin: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: base.colorScheme.inverseSurface,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: _nanoTextTheme.bodySmall?.copyWith(
          color: base.colorScheme.onInverseSurface,
          fontWeight: FontWeight.w500,
        ),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        textColor: c.onSurface,
        collapsedTextColor: c.onSurface,
        iconColor: c.primary,
        collapsedIconColor: c.onSurfaceVariant,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: isDark ? c.surface : c.backgroundElevated,
        surfaceTintColor: Colors.transparent,
      ),
    );
