// QUÉ: Contenedor popover de cristal anclado para opciones del navegador Nano.
// CÓMO: Emplea NanoAnchoredPopover con estética Liquid Glass para anclar el menú al botón web.
// POR QUÉ: Evita saltos visuales o cierres abruptos manteniendo el contexto de la pestaña (< 85 líneas).

import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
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
    this.isMusicMode = false,
    this.isShieldActive = true,
    required this.externalAppModeLabel,
  });

  final BrowserTabModel tab;
  final bool isBookmarked, isDesktopMode, isDarkModeWeb, isDataSaver, isMusicMode, isShieldActive;
  final String externalAppModeLabel;

  /// Devuelve la selección al navegador y adapta el alto en modo horizontal y vertical.
  static Future<String?> show({
    required BuildContext anchor,
    required BrowserTabModel tab,
    required bool isBookmarked,
    required bool isDesktopMode,
    required bool isDarkModeWeb,
    required bool isDataSaver,
    bool isMusicMode = false,
    bool isShieldActive = true,
    required String externalAppModeLabel,
  }) {
    final size = MediaQuery.sizeOf(anchor);
    final isCompactLandscape =
        MediaQuery.orientationOf(anchor) == Orientation.landscape &&
        size.height < 520;
    final maxHeight = math.min(
      isCompactLandscape ? 320.0 : 560.0,
      size.height * 0.84,
    );
    return showNanoAnchoredPopover<String>(
      anchorContext: anchor,
      label: 'Opciones del navegador',
      maxWidth: math.min(340.0, size.width * 0.92),
      maxHeight: maxHeight,
      borderWidth: 0,
      preferBelow: true,
      builder: (_) => BrowserOptionsSheet(
        tab: tab,
        isBookmarked: isBookmarked,
        isDesktopMode: isDesktopMode,
        isDarkModeWeb: isDarkModeWeb,
        isDataSaver: isDataSaver,
        isMusicMode: isMusicMode,
        isShieldActive: isShieldActive,
        externalAppModeLabel: externalAppModeLabel,
      ),
    );
  }

  /// Conserva una sola sábana del popover y habilita scroll con escala de texto grande.
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BrowserFloatingHeader(
            title: 'Opciones del navegador',
            subtitle: tab.displayHost.isEmpty
                ? 'Página actual'
                : tab.displayHost,
            icon: CupertinoIcons.globe,
          ),
          BrowserOptionsContent(
            tab: tab,
            isBookmarked: isBookmarked,
            isDesktopMode: isDesktopMode,
            isDarkModeWeb: isDarkModeWeb,
            isDataSaver: isDataSaver,
            isMusicMode: isMusicMode,
            isShieldActive: isShieldActive,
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
}
