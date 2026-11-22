import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/providers/app_providers.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_type.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';
import 'settings_slider_tile.dart';

/// Configuración para efectos de transparencia óptica (iOS GlassSurface).
class GlassSettingsCard extends StatelessWidget {
  final SettingsState state;
  final SettingsNotifier notifier;
  final NanoColors colors;

  const GlassSettingsCard({
    super.key,
    required this.state,
    required this.notifier,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AutomationSectionLabel('Efectos visuales'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              Icon(
                CupertinoIcons.circle_grid_hex,
                size: 20,
                color: state.glassEnabled
                    ? colors.primary
                    : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Transparencia de la interfaz',
                      style: textTheme.titleSmall?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.glassEnabled
                          ? 'Vidrio translúcido y desenfoque óptico activos.'
                          : 'Efectos desactivados para máximo rendimiento.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: state.glassEnabled,
                onChanged: notifier.setGlassEnabled,
              ),
            ],
          ),
        ),
        // Controles avanzados si está activo el motor de vidrio
        if (state.glassEnabled) ...[
          Divider(
            height: 1,
            color: colors.outlineVariant.withValues(alpha: 0.25),
          ),
          const SizedBox(height: 4),
          SettingsSliderTile(
            label: 'Claridad óptica',
            value: state.glassClarity,
            min: 0.0,
            max: 1.0,
            divisions: 20,
            fractionDigits: 2,
            onChanged: notifier.setGlassClarity,
            colors: colors,
          ),
          SettingsSliderTile(
            label: 'Opacidad',
            value: state.glassOpacity,
            min: 0.05,
            max: 1.00,
            divisions: 19,
            fractionDigits: 2,
            onChanged: notifier.setGlassOpacity,
            colors: colors,
          ),
          SettingsSliderTile(
            label: 'Desenfoque (Blur)',
            value: state.glassBlur,
            min: 0.0,
            max: 40.0,
            divisions: 40,
            fractionDigits: 0,
            unit: 'px',
            onChanged: notifier.setGlassBlur,
            colors: colors,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
            child: Container(
              height: isLandscape ? 64 : 78,
              decoration: BoxDecoration(
                color: colors.surfaceVariant.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.3),
                  width: 0.85,
                ),
              ),
              child: Center(
                child: GlassSurface(
                  opacity: state.glassOpacity,
                  clarity: state.glassClarity,
                  blur: state.glassBlur,
                  interactive: true,
                  radius: 10,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.hand_draw,
                        size: 14,
                        color: colors.onSurface,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Vista previa Glass',
                        style: NanoType.caption(
                          colors.onSurface,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
