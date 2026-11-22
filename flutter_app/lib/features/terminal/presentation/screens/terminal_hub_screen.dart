import 'dart:math' as math;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/widgets/nano_screen_shell.dart';
import 'package:nanoai/core/widgets/navigation/nano_glyph.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;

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
              Wrap(
                spacing: columnGap,
                runSpacing: 4,
                children: [
                  for (final destination in _destinations)
                    SizedBox(
                      width: tileWidth,
                      child: _TerminalDestinationTile(
                        destination: isIos && destination.route == '/terminal/shell'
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

// Mantiene los destinos activos de consola, agente CLI Antigravity y datos.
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
  (
    title: 'Base de datos',
    subtitle: 'Crea, depura y exporta tablas a Excel.',
    icon: NanoGlyphType.files,
    route: '/database',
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
