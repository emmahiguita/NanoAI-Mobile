import 'package:flutter/widgets.dart';

/// Mantiene el cuerpo flexible y da desplazamiento propio a las barras
/// cuando el teclado, la ventana o el texto les dejan poca altura.
class NanoViewportColumn extends StatelessWidget {
  const NanoViewportColumn({
    super.key,
    required this.body,
    this.header,
    this.footer,
  });

  final Widget body;
  final Widget? header, footer;

  /// Las barras conservan su tamaño natural hasta alcanzar su cuota de alto.
  /// El cuerpo recibe el sobrante y conserva su propio controlador de scroll.
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header case final top?)
              _scrollableBar(top, height * (footer == null ? .55 : .35)),
            Expanded(key: const ValueKey('viewport-body'), child: body),
            if (footer case final bottom?)
              _scrollableBar(
                bottom,
                height * (header == null ? .75 : .55),
                reverse: true,
              ),
          ],
        );
      },
    );
  }

  /// En el pie quedan a la vista primero los controles de escritura y envío.
  Widget _scrollableBar(
    Widget child,
    double maxHeight, {
    bool reverse = false,
  }) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        primary: false,
        reverse: reverse,
        child: child,
      ),
    );
  }
}
