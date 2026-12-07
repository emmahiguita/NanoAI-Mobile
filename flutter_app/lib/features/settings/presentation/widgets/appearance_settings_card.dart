import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';

part 'appearance_theme_tile.part.dart';

/// Tarjeta de presentación para seleccionar el tema universal de Nano AI.
/// QUÉ HACE: Muestra una vista previa en vivo de la paleta activa, un filtro segmentado
///   (`Todos` / `Oscuros` / `Claros`) y las paletas profesionales de [NanoThemeCatalog.all].
/// CÓMO FUNCIONA: Normaliza alias legados vía [NanoThemeCatalog.normalize], filtra sin
///   duplicar listas y delega el cambio al notifier superior con feedback háptico.
/// POR QUÉ EXISTE: Organiza los 25 temas en Ajustes sin saturar el scroll (< 195 líneas, SRP).
class AppearanceSettingsCard extends StatefulWidget {
  final NanoColors colors;
  final String currentThemeMode;
  final ValueChanged<String> onThemeChanged;

  const AppearanceSettingsCard({
    super.key,
    required this.colors,
    required this.currentThemeMode,
    required this.onThemeChanged,
  });

  @override
  State<AppearanceSettingsCard> createState() => _AppearanceSettingsCardState();
}

class _AppearanceSettingsCardState extends State<AppearanceSettingsCard> {
  int _filterIndex = 0;

  @override
  Widget build(BuildContext context) {
    final activeSpec = NanoThemeCatalog.specFor(widget.currentThemeMode);
    final darkSpecs = NanoThemeCatalog.all.where((t) => t.isDarkTheme).toList();
    final lightSpecs = NanoThemeCatalog.all.where((t) => t.isLightTheme).toList();
    final autoSpecs = NanoThemeCatalog.all
        .where((t) => !t.isDarkTheme && !t.isLightTheme)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildLivePalettePreview(activeSpec),
        const SizedBox(height: 10),
        _buildFilterBar(darkSpecs.length, lightSpecs.length),
        const SizedBox(height: 10),
        if (_filterIndex == 0 || _filterIndex == 1) ...[
          ..._buildGroup('Temas oscuros (${darkSpecs.length})', darkSpecs, activeSpec.id),
          const SizedBox(height: 10),
        ],
        if (_filterIndex == 0 || _filterIndex == 2) ...[
          ..._buildGroup('Temas claros (${lightSpecs.length})', lightSpecs, activeSpec.id),
          const SizedBox(height: 10),
        ],
        if (_filterIndex == 0)
          ..._buildGroup('Automático', autoSpecs, activeSpec.id),
      ],
    );
  }

  /// Barra segmentada compacta para filtrar paletas oscuras, claras o catálogo completo.
  Widget _buildFilterBar(int darkCount, int lightCount) => SegmentedButton<int>(
    showSelectedIcon: false,
    style: const ButtonStyle(
      visualDensity: VisualDensity.compact,
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
    ),
    segments: [
      ButtonSegment(
        value: 0,
        label: Text('Todos (${NanoThemeCatalog.all.length})', maxLines: 1, softWrap: false),
      ),
      ButtonSegment(
        value: 1,
        label: Text('Oscuros ($darkCount)', maxLines: 1, softWrap: false),
      ),
      ButtonSegment(
        value: 2,
        label: Text('Claros ($lightCount)', maxLines: 1, softWrap: false),
      ),
    ],
    selected: {_filterIndex},
    onSelectionChanged: (sel) => setState(() => _filterIndex = sel.first),
  );

  /// Muestra en vivo los 4 roles clave de la paleta activa (fondo, superficie, primario y contenedor).
  Widget _buildLivePalettePreview(NanoThemeSpec active) {
    final colors = widget.colors;
    final isDark = NanoPaletteBrightness.isDark(colors);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: isDark ? 0.45 : 0.70),
          width: 0.85,
        ),
      ),
      child: Row(
        children: [
          for (final swatch in [
            colors.background,
            colors.surfaceVariant,
            colors.primaryContainer,
            colors.primary,
          ])
            Container(
              width: 14,
              height: 28,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: swatch,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.45),
                  width: 0.6,
                ),
              ),
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  active.id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                Text(
                  active.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Activo',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colors.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildGroup(
    String label,
    List<NanoThemeSpec> specs,
    String activeId,
  ) => [
    AutomationSectionLabel(label),
    const SizedBox(height: 4),
    for (var i = 0; i < specs.length; i++) ...[
      if (i > 0)
        Divider(
          height: 1,
          thickness: 0.6,
          indent: 48,
          endIndent: 8,
          color: widget.colors.outlineVariant.withValues(alpha: 0.20),
        ),
      _ThemeTile(
        id: specs[i].id,
        sublabel: specs[i].sublabel,
        bgSample: specs[i].previewBg,
        accentSample: specs[i].previewAccent,
        icon: specs[i].icon,
        isSelected: activeId == specs[i].id,
        colors: widget.colors,
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onThemeChanged(specs[i].id);
        },
      ),
    ],
  ];
}
