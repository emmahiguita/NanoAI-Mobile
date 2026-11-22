// agy_control_sheet_helpers.part.dart — Contenedores de tarjeta, grupos y cuentas para el Centro de Control.
//
// QUÉ HACE:
// Provee la infraestructura de renderizado de grupos y acciones contextuales.
//
// CÓMO FUNCIONA:
// 1. [_buildGroup]: Crea un encabezado con icono en miniatura y etiqueta en mayúsculas,
//    seguido por una tarjeta contenedora que divide cada [AgyActionItem] con un [Divider] sutil.
// 2. [_cardContainer]: Aplica bordes suaves redondeados (`radius: 16`), anti-aliasing y color
//    de fondo contrastado con el tema (Dark/Light) sin saturar la pantalla.
// 3. [_run]: Cierra la hoja antes de despachar el comando o bytes al PTY.
//
// POR QUÉ:
// Mantiene cada archivo por debajo de 200 líneas (SRP), facilitando mantenimiento y extensibilidad.
part of 'agy_control_sheet.dart';

extension _AgyControlSheetHelpers on AgyControlSheet {
  /// Construye un bloque temático plano sin tarjetas ni bordes pesados, con divisores sutiles.
  Widget _buildGroup({
    required String title,
    required IconData icon,
    required ColorScheme scheme,
    required bool isDark,
    required List<Widget> children,
  }) {
    final dividerColor = scheme.outlineVariant.withValues(
      alpha: isDark ? 0.18 : 0.25,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 4),
          child: Row(
            children: [
              Icon(icon, size: 13, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        for (int i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1)
            Divider(height: 1, indent: 33, endIndent: 4, color: dividerColor),
        ],
      ],
    );
  }

  /// Cierra la sábana modal y ejecuta la acción seleccionada sin bloqueos de interfaz.
  void _run(BuildContext context, VoidCallback action) {
    if (embedded) {
      onClose?.call();
    } else {
      Navigator.maybePop(context);
    }
    action();
  }
}
