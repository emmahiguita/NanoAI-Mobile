part of 'nano_desktop_split_workspace.dart';

/// Aloja los menús, diálogos y cabeceras del panel junto al navegador principal.
class _DesktopPanelNavigator extends StatelessWidget {
  const _DesktopPanelNavigator({required this.child});

  final Widget child;

  /// Aísla la barrera semántica de las rutas para que el divisor siga accesible.
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: Navigator(
      pages: [
        MaterialPage<void>(
          key: const ValueKey('desktop-workspace'),
          canPop: false,
          child: child,
        ),
      ],
      // La única página declarativa vive mientras el panel esté abierto.
      onDidRemovePage: (_) {},
    ),
  );
}
