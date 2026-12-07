// nano_desktop_interaction_layer.dart — Scroll suave, atajos de teclado y transiciones PC (< 160 líneas).
//
// QUÉ HACE:
// Centraliza la ergonomía de escritorio para Windows/Linux/macOS:
// 1. `NanoDesktopScrollBehavior`: habilita rueda de ratón, trackpad, arrastre táctil y
//    barras de desplazamiento finas con física fluida en toda la app.
// 2. `NanoDesktopKeyboardShortcuts`: inyecta atajos globales (`Ctrl+1..4`) mediante
//    `CallbackShortcuts` sin listeners manuales ni fugas de memoria.
// 3. `NanoDesktopBranchTransition`: aplica transición suave `route-fade` + micro-escala
//    respetando `MediaQuery.disableAnimationsOf(context)`.
//
// CÓMO FUNCIONA:
// Se monta en `MaterialApp.router` (`scrollBehavior`) y en `ScaffoldShell`.
//
// POR QUÉ EXISTE:
// Aísla la lógica de teclado, scroll y transiciones bajo SRP (< 199 líneas).
library;

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'nano_desktop_scale_wrapper.part.dart';

/// Escala global de zoom interactivo en escritorio PC (0.70x a 1.35x, base 0.90x).
final nanoDesktopZoomProvider = StateProvider<double>((ref) => 0.90);

/// Comportamiento de scroll universal para escritorio: suave, con soporte de ratón,
/// trackpad y barra delgada no intrusiva.
class NanoDesktopScrollBehavior extends MaterialScrollBehavior {
  const NanoDesktopScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    final platform = getPlatform(context);
    if (platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS) {
      return const ClampingScrollPhysics(
        parent: RangeMaintainingScrollPhysics(),
      );
    }
    return super.getScrollPhysics(context);
  }

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final platform = getPlatform(context);
    if (platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS) {
      return Scrollbar(
        controller: details.controller,
        thickness: 6,
        radius: const Radius.circular(8),
        interactive: true,
        child: child,
      );
    }
    return super.buildScrollbar(context, child, details);
  }
}

/// Atajos de teclado globales en escritorio (`Ctrl+1` Inicio, `Ctrl+2` Chat,
/// `Ctrl+3` Modelos, `Ctrl+4` Ajustes, `Ctrl+5` Navegador, `Ctrl+6` Terminal).
class NanoDesktopKeyboardShortcuts extends StatelessWidget {
  const NanoDesktopKeyboardShortcuts({
    super.key,
    required this.onGoHome,
    required this.onOpenChat,
    required this.onGoModels,
    required this.onGoSettings,
    this.onOpenBrowser,
    this.onGoTerminal,
    this.onToggleSplitPane,
    required this.child,
  });

  final VoidCallback onGoHome;
  final VoidCallback onOpenChat;
  final VoidCallback onGoModels;
  final VoidCallback onGoSettings;
  final VoidCallback? onOpenBrowser;
  final VoidCallback? onGoTerminal;
  final VoidCallback? onToggleSplitPane;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final isDesktop =
        platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS;
    if (!isDesktop) return child;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.digit1, control: true):
            onGoHome,
        const SingleActivator(LogicalKeyboardKey.digit2, control: true):
            onOpenChat,
        const SingleActivator(LogicalKeyboardKey.digit3, control: true):
            onGoModels,
        const SingleActivator(LogicalKeyboardKey.digit4, control: true):
            onGoSettings,
        if (onOpenBrowser != null)
          const SingleActivator(LogicalKeyboardKey.digit5, control: true):
              onOpenBrowser!,
        if (onGoTerminal != null)
          const SingleActivator(LogicalKeyboardKey.digit6, control: true):
              onGoTerminal!,
        if (onToggleSplitPane != null)
          const SingleActivator(LogicalKeyboardKey.backslash, control: true):
              onToggleSplitPane!,
      },
      child: child,
    );
  }
}
