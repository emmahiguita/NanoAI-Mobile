import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../../theme/design_tokens.dart';
import '../../theme/nano_breakpoint.dart';
import 'markdown_block_models.dart';

part 'adaptive_markdown_table_views.part.dart';
part 'adaptive_markdown_table_tabular.part.dart';

/// Renderizador adaptativo de tablas Markdown (Responsive Table-to-Stack).
///
/// En pantallas compactas (teléfonos `< 600 dp`) o cuando el ancho requerido por
/// las columnas supera el espacio útil, transforma automáticamente la tabla en
/// tarjetas verticales legibles («Vista móvil») conservando todos los campos y
/// evitando partir palabras entre sílabas. En pantallas amplias muestra una
/// tabla tradicional con anchos mínimos garantizados y scroll horizontal seguro.
class AdaptiveMarkdownTable extends StatefulWidget {
  const AdaptiveMarkdownTable({
    super.key,
    required this.table,
    required this.styleSheet,
    this.isUser = false,
    this.selectable = true,
  });

  final MarkdownTableBlock table;
  final MarkdownStyleSheet styleSheet;
  final bool isUser;
  final bool selectable;

  @override
  State<AdaptiveMarkdownTable> createState() => _AdaptiveMarkdownTableState();
}

class _AdaptiveMarkdownTableState extends State<AdaptiveMarkdownTable> {
  final ScrollController _horizontalController = ScrollController();
  bool _forceTabular = false;

  @override
  void dispose() {
    _horizontalController.dispose();
    super.dispose();
  }

  /// Determina si la tabla debe transformarse en pila vertical según el ancho real.
  bool _shouldUseStackedMode(
    double availableWidth,
    double screenWidth,
    double textScale,
  ) {
    if (widget.table.columnCount < 2) return false;
    final requiredWidth = widget.table.estimateMinimumReadableWidth(textScale);
    final isCompactViewport =
        screenWidth < NanoBreakpoints.compactMax || availableWidth < 520;
    if (isCompactViewport &&
        (widget.table.columnCount >= 3 || requiredWidth > availableWidth)) {
      return true;
    }
    return availableWidth < 480 && requiredWidth > availableWidth;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.sizeOf(context).width;
        final availableWidth =
            constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : screenWidth;
        final textScale = MediaQuery.textScalerOf(
          context,
        ).scale(1.0).clamp(0.85, 2.2);
        final canStack = _shouldUseStackedMode(
          availableWidth,
          screenWidth,
          textScale,
        );
        final showStacked = canStack && !_forceTabular;

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: showStacked
              ? _buildStackedView(context, availableWidth)
              : _buildTabularView(
                  context,
                  availableWidth,
                  textScale,
                  showModeToggle: canStack,
                ),
        );
      },
    );
  }
}
