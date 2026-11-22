import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';

part 'appearance_theme_tile.part.dart';

/// Tarjeta de presentación para la selección de apariencia y paleta cromática global.
///
/// 1. Qué hace: Renderiza una lista vertical con separadores horizontales donde cada
///    tema se presenta con su icono, título legible, chip cromático y botón de radio.
/// 2. Para qué sirve: Permite al usuario alternar entre los 6 temas oficiales de Nano AI
///    sin redundancia textual ni distorsión tipográfica.
/// 3. Cómo funciona: Evalúa el modo activo mediante [_isOptionSelected] y construye filas
///    [_ThemeTile] separadas por [Divider] dentro de una [AutomationSurfaceCard].
/// 4. Entradas y salidas: Recibe [colors], [currentThemeMode] y emite el ID seleccionado
///    mediante el callback [onThemeChanged].
/// 5. Dependencias: Tokens visuales [NanoColors], [AutomationSurfaceCard] y [HapticFeedback].
/// 6. Estado modificado: No muta estado local; delega al `SettingsNotifier` superior.
/// 7. Errores controlados: Normaliza alias heredados ('Oscuro', 'Claro', 'Grisáceo', 'Opaco').
/// 8. Responsabilidad arquitectónica: Capa Presentation (widget puro de preferencias visuales).
class AppearanceSettingsCard extends StatelessWidget {
  final NanoColors colors;
  final String currentThemeMode;
  final ValueChanged<String> onThemeChanged;

  const AppearanceSettingsCard({
    super.key,
    required this.colors,
    required this.currentThemeMode,
    required this.onThemeChanged,
  });

  /// Determina si la opción [id] corresponde al tema activo, contemplando alias legados
  /// de versiones previas para evitar estados huérfanos sin radio seleccionado.
  bool _isOptionSelected(String id) {
    if (currentThemeMode == id) return true;
    if (id == 'Negro y Azul' && currentThemeMode == 'Oscuro') return true;
    if (id == 'Azul y Blanco' && currentThemeMode == 'Claro') return true;
    if (id == 'Gris Espacial' &&
        (currentThemeMode == 'Grisáceo' ||
            currentThemeMode == 'Opaco' ||
            currentThemeMode == 'Clásico')) {
      return true;
    }
    return false;
  }

  /// Construye la sección de Apariencia en formato de lista vertical con separadores,
  /// chip de muestra por cada tema y radio botón de selección exclusiva.
  @override
  Widget build(BuildContext context) {
    final options = [
      (
        'Negro y Azul',
        'Azul acero',
        const NanoBlueDarkColors().background,
        const NanoBlueDarkColors().primary,
        CupertinoIcons.moon_stars,
      ),
      (
        'Negro y Violeta',
        'Violeta neón',
        const NanoVioletDarkColors().background,
        const NanoVioletDarkColors().primary,
        CupertinoIcons.sparkles,
      ),
      (
        'Azul y Blanco',
        'Azul claro',
        const NanoClassicLightColors().background,
        const NanoClassicLightColors().primary,
        CupertinoIcons.sun_max,
      ),
      (
        'Violeta y Blanco',
        'Violeta real',
        const NanoVioletLightColors().background,
        const NanoVioletLightColors().primary,
        CupertinoIcons.paintbrush,
      ),
      (
        'Esmeralda y Blanco',
        'Verde frost',
        const NanoLightColors().background,
        const NanoLightColors().primary,
        CupertinoIcons.leaf_arrow_circlepath,
      ),
      (
        'Gris Espacial',
        'Titanio ámbar',
        const NanoSpaceGrayColors().background,
        const NanoSpaceGrayColors().primary,
        CupertinoIcons.layers,
      ),
      (
        'Sistema',
        'Automático',
        const NanoSystemDarkColors().background,
        const NanoSystemLightColors().primary,
        CupertinoIcons.circle_lefthalf_fill,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AutomationSectionLabel('Tema'),
        const SizedBox(height: 6),
        for (int i = 0; i < options.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 0.6,
              indent: 48,
              endIndent: 8,
              color: colors.outlineVariant.withValues(alpha: 0.20),
            ),
          _ThemeTile(
            id: options[i].$1,
            sublabel: options[i].$2,
            bgSample: options[i].$3,
            accentSample: options[i].$4,
            icon: options[i].$5,
            isSelected: _isOptionSelected(options[i].$1),
            colors: colors,
            onTap: () {
              HapticFeedback.selectionClick();
              onThemeChanged(options[i].$1);
            },
          ),
        ],
      ],
    );
  }
}
