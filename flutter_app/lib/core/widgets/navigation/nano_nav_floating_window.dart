import 'package:flutter/material.dart';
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
      color: colors.outlineVariant.withValues(alpha: 0.42),
      width: 0.9,
    );
    const corner = Radius.circular(24);
    final radius = onRight
        ? const BorderRadius.horizontal(left: corner)
        : const BorderRadius.horizontal(right: corner);
    // Superficie M3 limpia casi opaca (0.985) sin BackdropFilter: evita sangrado
    // de texto de páginas oscuras sobre el menú y conserva 90/120 Hz al arrastrar.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow.withValues(alpha: 0.985),
        borderRadius: radius,
        border: Border(
          left: onRight ? borderSide : BorderSide.none,
          right: onRight ? BorderSide.none : borderSide,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: Offset(onRight ? -6 : 6, 0),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: 'Menú de navegación $kNanoDisplayName',
          child: Material(
            type: MaterialType.transparency,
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
