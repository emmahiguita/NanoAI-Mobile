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
    const options = [
      (
        'Negro y Azul',
        'Azul acero',
        Color(0xFF0D1117),
        Color(0xFF91A9BB),
        Icons.dark_mode_rounded,
      ),
      (
        'Negro y Violeta',
        'Violeta neón',
        Color(0xFF000000),
        Color(0xFFA855F7),
        Icons.auto_awesome_rounded,
      ),
      (
        'Azul y Blanco',
        'Azul claro',
        Color(0xFFFFFFFF),
        Color(0xFF0284C7),
        Icons.wb_sunny_rounded,
      ),
      (
        'Violeta y Blanco',
        'Violeta real',
        Color(0xFFFFFFFF),
        Color(0xFF7C3AED),
        Icons.palette_rounded,
      ),
      (
        'Gris Espacial',
        'Titanio mate',
        Color(0xFF1E2633),
        Color(0xFF94A3B8),
        Icons.layers_rounded,
      ),
      (
        'Sistema',
        'Automático',
        Color(0xFF334155),
        Color(0xFFCBD5E1),
        Icons.brightness_auto_rounded,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AutomationSectionLabel('Apariencia'),
        AutomationSurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: colors.surfaceVariant.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        Icons.palette_outlined,
                        color: colors.primary,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tema del sistema',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: colors.onSurface,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Selecciona la paleta cromática activa en toda la interfaz.',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: colors.onSurfaceVariant,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                thickness: 0.7,
                color: colors.outlineVariant.withValues(alpha: 0.25),
              ),
              for (int i = 0; i < options.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 0.6,
                    indent: 48,
                    endIndent: 12,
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
          ),
        ),
      ],
    );
  }
}
