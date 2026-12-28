import 'package:flutter/material.dart';

import '../../../../core/theme/nano_breakpoint.dart';
import '../../../../core/widgets/navigation/nano_nav_constants.dart';
import '../automation_visual_theme.dart';

/// El mismo ancho y reserva del dock para todas las pestañas de Nano Negocio.
class NanoBusinessList extends StatelessWidget {
  const NanoBusinessList({super.key, required this.children});

  final List<Widget> children;

  /// Mantiene controles accesibles en pantallas estrechas y texto ampliado.
  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: NanoBreakpoints.mediumMax),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            4,
            16,
            landscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve,
          ),
          children: children,
        ),
      ),
    );
  }
}

/// Agrupa filas con divisores, sin envolver cada sección en otra superficie.
class NanoBusinessSection extends StatelessWidget {
  const NanoBusinessSection(this.title, {super.key, required this.children});

  final String title;
  final List<Widget> children;

  /// Dibuja el encabezado según el tema y permite que ocupe varias líneas.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 18, 12, 4),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: visual.text,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const Divider(height: 1, indent: 12, endIndent: 12),
          child,
        ],
      ],
    );
  }
}

/// Reutiliza el resultado real del guardado para el feedback del módulo.
void showBusinessNotice(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
}

/// Abre el editor existente y confirma el cambio solo si se guardó.
Future<void> editBusinessValue<T>(
  BuildContext context, {
  required WidgetBuilder editor,
  required Future<bool> Function(T) save,
}) async {
  final value = await showDialog<T>(context: context, builder: editor);
  if (value == null || !context.mounted) return;
  bool saved;
  try {
    saved = await save(value);
  } catch (_) {
    saved = false;
  }
  if (!context.mounted) return;
  showBusinessNotice(
    context,
    saved ? 'Cambios guardados.' : 'No se pudo guardar. Vuelve a intentarlo.',
  );
}
