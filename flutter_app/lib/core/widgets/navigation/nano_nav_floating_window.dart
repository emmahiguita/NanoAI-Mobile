import 'package:flutter/material.dart';
import '../glass_surface.dart';
import 'nano_destination.dart';
import 'nano_drawer_layout.dart';
import 'nano_nav_constants.dart';
import 'nano_nav_drawer_content.dart';
import 'nano_nav_floating_window_header.dart';

/// Superficie única del panel lateral de navegación (izquierdo o derecho),
/// de alto completo y sin doble sábana.
class NanoNavFloatingWindow extends StatelessWidget {
  const NanoNavFloatingWindow({
    super.key,
    required this.selected,
    required this.location,
    required this.onDestinationSelected,
    required this.onCloseMenu,
    required this.onDismiss,
    required this.onRestoreBar,
    this.onSideChange,
    this.onRight = false,
    this.contextualContent,
  });

  final NanoDestination? selected;
  final String location;
  final ValueChanged<NanoDestination> onDestinationSelected;
  final VoidCallback onCloseMenu;
  final VoidCallback onDismiss, onRestoreBar;
  final ValueChanged<bool>? onSideChange;
  final bool onRight;
  final Widget? contextualContent;

  /// Mantiene una sola lámina continua de arriba abajo con divisoria lateral limpia
  /// y cabecera ejecutiva fija en la parte superior.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final borderSide = BorderSide(
      color: colors.outlineVariant.withValues(alpha: 0.24),
    );
    // Desactiva BackdropFilter sobre el drawer completo: un blur móvil encima de
    // WebView/video (Hybrid Composition) fuerza readback GPU completo por cuadro y
    // desploma los FPS al arrastrar el menú mientras suena música en cualquier Android.
    return GlassSurface(
      radius: 0,
      borderWidth: 0,
      depth: 0,
      padding: EdgeInsets.zero,
      interactive: false,
      hasBackdropBlur: false,
      opacity: .94,
      intensity: .36,
      blur: 0,
      tint: colors.surfaceContainerLow,
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: 'Menú de navegación $kNanoDisplayName',
        child: Material(
          type: MaterialType.transparency,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                left: onRight ? borderSide : BorderSide.none,
                right: onRight ? BorderSide.none : borderSide,
              ),
            ),
            child: SafeArea(
              left: !onRight,
              right: onRight,
              child: Padding(
                padding: EdgeInsets.only(
                  top: NanoDrawerLayout.gap,
                  bottom: bottomInset,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (contextualContent != null)
                      Expanded(child: contextualContent!)
                    else ...[
                      NanoNavFloatingWindowHeader(
                        onClose: onDismiss,
                        onRestoreBar: onRestoreBar,
                        onSideChange: onSideChange,
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          child: NanoNavDrawerContent(
                            selected: selected,
                            location: location,
                            onDestinationSelected: onDestinationSelected,
                            onCloseMenu: onCloseMenu,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
