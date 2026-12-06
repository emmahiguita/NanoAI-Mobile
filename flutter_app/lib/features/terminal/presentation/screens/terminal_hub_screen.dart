import 'dart:math' as math;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_screen_shell.dart';
import 'package:nanoai/core/widgets/navigation/nano_glyph.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;

part 'terminal_desktop_workspace.part.dart';

/// Entrada de Terminal. Abre cada herramienta por su ruta y carga el entorno
/// solo cuando se entra en él.
class TerminalHubScreen extends StatelessWidget {
  const TerminalHubScreen({super.key});

  /// Distribuye los accesos en dos columnas si el ancho y la letra lo permiten.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return NanoScreenShell(
      title: 'Terminal',
      drawerInHeader: true,
      backgroundColor: scheme.surface,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktopHost =
              !kIsWeb &&
              (defaultTargetPlatform == TargetPlatform.windows ||
                  defaultTargetPlatform == TargetPlatform.linux ||
                  defaultTargetPlatform == TargetPlatform.macOS);
          if (isDesktopHost && constraints.maxWidth >= 820) {
            final desktopDests = [
              for (final d in _destinations)
                d.route == '/terminal/shell'
                    ? (
                        title: 'Consola PC',
                        subtitle:
                            'Ejecuta comandos PowerShell, Shell y automatización nativa en tu PC.',
                        icon: d.icon,
                        route: d.route,
                      )
                    : d,
            ];
            return _TerminalDesktopWorkspace(destinations: desktopDests);
          }
          const horizontalPadding = 16.0;
          const columnGap = 16.0;
          final width = math.max(
            0.0,
            constraints.maxWidth - horizontalPadding * 2,
          );
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          final tileWidth = width >= 560 * scale
              ? (width - columnGap) / 2
              : width;

          return ListView(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8,
              horizontalPadding,
              math.max(
                isLandscape
                    ? kNanoBarScrollReserveLandscape
                    : kNanoBarScrollReserve,
                MediaQuery.paddingOf(context).bottom + 20.0,
              ),
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Wrap(
                    spacing: columnGap,
                    runSpacing: 4,
                    children: [
                      for (final destination in _destinations)
                        SizedBox(
                          width: math.min(tileWidth, (960 - columnGap) / 2),
                          child: _TerminalDestinationTile(
                            destination:
                                isIos && destination.route == '/terminal/shell'
                                ? (
                                    title: 'Consola iOS',
                                    subtitle:
                                        'Shell POSIX en sandbox iOS (archivos, pipes, HTTP y utilidades).',
                                    icon: destination.icon,
                                    route: destination.route,
                                  )
                                : destination,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

typedef _TerminalDestination = ({
  String title,
  String subtitle,
  NanoGlyphType icon,
  String route,
});

// Mantiene los destinos activos de consola y agente CLI Antigravity.
const List<_TerminalDestination> _destinations = [
  (
    title: 'Consola',
    subtitle: 'Trabaja en Linux y ejecuta herramientas de Automatización.',
    icon: NanoGlyphType.terminal,
    route: '/terminal/shell',
  ),
  (
    title: 'Antigravity CLI',
    subtitle: 'Inicia el agente interactivo agy en consola PTY.',
    icon: NanoGlyphType.assistant,
    route: '/terminal/shell?cmd=agy',
  ),
];

/// Toda la fila abre el destino. La flecha indica que Atrás vuelve a Terminal.
class _TerminalDestinationTile extends StatelessWidget {
  const _TerminalDestinationTile({required this.destination});

  final _TerminalDestination destination;

  /// Usa Material y los glifos del tema sin animación ambiental ni imágenes.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      leading: NanoIcon(
        type: destination.icon,
        color: scheme.onSurface,
        glow: false,
      ),
      title: Text(destination.title),
      subtitle: Text(destination.subtitle),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: scheme.onSurfaceVariant,
      ),
      onTap: () => context.push(destination.route),
    );
  }
}
