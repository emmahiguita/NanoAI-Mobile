import 'package:flutter/material.dart';

/// Separa el área desplazable del teclado y, cuando corresponde, del dock.
class NanoDockViewport extends StatelessWidget {
  const NanoDockViewport({
    super.key,
    required this.child,
    required this.keyboardInset,
    required this.reserve,
    required this.fullBleed,
    required this.protectTop,
    this.dock,
  });

  final Widget child;
  final Widget? dock;
  final double keyboardInset, reserve;
  final bool fullBleed, protectTop;

  /// La columna mide el dock en el mismo layout y conserva el árbol de la página.
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottomReserve = fullBleed || keyboardInset > 0 ? 0.0 : reserve;
    final integratedDock = dock;
    final content = MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(
          bottom: integratedDock == null
              ? media.padding.bottom + bottomReserve
              : 0,
        ),
        viewPadding: media.viewPadding.copyWith(
          bottom: integratedDock == null
              ? media.viewPadding.bottom + bottomReserve
              : 0,
        ),
        viewInsets: media.viewInsets.copyWith(
          bottom: fullBleed ? media.viewInsets.bottom : 0,
        ),
      ),
      child: SafeArea(
        top: protectTop && !fullBleed,
        bottom: false,
        child: child,
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: fullBleed ? 0 : keyboardInset),
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: content),
            if (integratedDock != null)
              // Con poca altura el compositor puede desplazarse sin cubrir la lista.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * .75,
                ),
                child: SingleChildScrollView(
                  primary: false,
                  reverse: true,
                  child: integratedDock,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
