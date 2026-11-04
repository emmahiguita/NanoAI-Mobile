import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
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

  /// Presenta un acceso accesible y separa el scroll interno del estado del grupo.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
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
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    NanoGlyph(
                      type: widget.icon,
                      color: colors.onSurfaceVariant,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.label,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.description,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    NanoGlyph(
                      type: _expanded
                          ? NanoGlyphType.chevronUp
                          : NanoGlyphType.chevronDown,
                      color: colors.onSurfaceVariant,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_expanded)
          NanoPageStorageScope(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final card in widget.cards) ...[
                  const SizedBox(height: 12),
                  card,
                ],
              ],
            ),
          ),
      ],
    );
  }
}
