import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/core/widgets/navigation/nano_glyph.dart';
import 'package:nanoai/core/widgets/nano_page_storage_scope.dart';

/// Categoría plegable que mantiene las tarjetas y sus acciones originales.
/// Solo monta el contenido abierto para evitar trabajo de secciones ocultas.
class SettingsGroup extends StatefulWidget {
  final String label;
  final String description;
  final NanoGlyphType icon;
  final List<Widget> cards;

  const SettingsGroup({
    super.key,
    required this.label,
    required this.description,
    required this.icon,
    required this.cards,
  });

  /// Conserva la apertura local mientras cambia el tema o el ancho disponible.
  @override
  State<SettingsGroup> createState() => _SettingsGroupState();
}

class _SettingsGroupState extends State<SettingsGroup> {
  bool _expanded = false;

  /// Alterna la categoría y recuerda la elección durante el desplazamiento.
  void _toggle() {
    setState(() => _expanded = !_expanded);
    PageStorage.maybeOf(context)?.writeState(context, _expanded);
  }

  /// Recupera la categoría al reconstruir las columnas adaptativas de Ajustes.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stored = PageStorage.maybeOf(context)?.readState(context);
    if (stored is bool) _expanded = stored;
  }

  /// Mapea la categoría a un glifo Cupertino limpio y consistente con Inicio.
  IconData _cupertinoIcon() => switch (widget.icon) {
    NanoGlyphType.tuning => CupertinoIcons.slider_horizontal_3,
    NanoGlyphType.assistant => CupertinoIcons.sparkles,
    NanoGlyphType.automation => CupertinoIcons.bolt,
    NanoGlyphType.security => CupertinoIcons.lock_shield,
    _ => CupertinoIcons.gear,
  };

  /// Presenta un acceso accesible con squircle iOS y separa el scroll del estado.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = NanoPaletteBrightness.isDark(colors);
    final badgeBg = _expanded
        ? colors.primary.withValues(alpha: isDark ? 0.16 : 0.10)
        : colors.surfaceVariant.withValues(alpha: isDark ? 0.48 : 0.70);
    final badgeFg = _expanded ? colors.primary : colors.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: _toggle,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(_cupertinoIcon(), size: 19, color: badgeFg),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.label,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              height: 1.25,
                              color: colors.onSurface,
                              decoration: TextDecoration.none,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.description,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              height: 1.3,
                              color: colors.onSurfaceVariant,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0.0,
                      duration: NanoMotion.reduceMotion(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      child: Icon(
                        CupertinoIcons.chevron_down,
                        color: colors.onSurfaceVariant.withValues(alpha: 0.60),
                        size: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: NanoMotion.reduceMotion(context)
              ? Duration.zero
              : const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _expanded
              ? NanoPageStorageScope(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final card in widget.cards) ...[
                        const SizedBox(height: 12),
                        card,
                      ],
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
