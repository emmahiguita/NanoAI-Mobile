// QUÉ: Contenedor popover de cristal anclado para opciones del navegador Nano.
// CÓMO: Emplea NanoAnchoredPopover con estética Liquid Glass para anclar el menú al botón web.
// POR QUÉ: Evita saltos visuales o cierres abruptos manteniendo el contexto de la pestaña (< 85 líneas).

import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/nano_anchored_popover.dart';
import '../../domain/browser_tab_model.dart';
import 'browser_options_content.dart';
import 'browser_floating_panel.dart';

class BrowserOptionsSheet extends StatelessWidget {
  const BrowserOptionsSheet({
    super.key,
    required this.tab,
    required this.isBookmarked,
    required this.isDesktopMode,
    required this.isDarkModeWeb,
    required this.isDataSaver,
    required this.externalAppModeLabel,
  });

  final BrowserTabModel tab;
  final bool isBookmarked, isDesktopMode, isDarkModeWeb, isDataSaver;
  final String externalAppModeLabel;

  /// Devuelve la selección al navegador y cede espacio a la página horizontal.
  static Future<String?> show({
    required BuildContext anchor,
    required BrowserTabModel tab,
    required bool isBookmarked,
    required bool isDesktopMode,
    required bool isDarkModeWeb,
    required bool isDataSaver,
    required String externalAppModeLabel,
  }) => showNanoAnchoredPopover<String>(
    anchorContext: anchor,
    label: 'Opciones del navegador',
    maxWidth: 320,
    maxHeight: MediaQuery.orientationOf(anchor) == Orientation.landscape
        ? 280
        : 380,
    borderWidth: 0,
    preferBelow: true,
    builder: (_) => BrowserOptionsSheet(
      tab: tab,
      isBookmarked: isBookmarked,
      isDesktopMode: isDesktopMode,
      isDarkModeWeb: isDarkModeWeb,
      isDataSaver: isDataSaver,
      externalAppModeLabel: externalAppModeLabel,
    ),
  );

  /// Conserva el desplazamiento con teclado o letra ampliada.
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    primary: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrowserFloatingHeader(
          title: 'Opciones del navegador',
          subtitle: tab.displayHost.isEmpty ? 'Página actual' : tab.displayHost,
          icon: Icons.language_outlined,
        ),
        BrowserOptionsContent(
          tab: tab,
          isBookmarked: isBookmarked,
          isDesktopMode: isDesktopMode,
          isDarkModeWeb: isDarkModeWeb,
          isDataSaver: isDataSaver,
          externalAppModeLabel: externalAppModeLabel,
          onAction: (action) {
            if (ModalRoute.of(context)?.isCurrent == true) {
              Navigator.of(context).pop(action);
            }
          },
        ),
      ],
    ),
  );
}
