import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/theme/app_theme.dart';
import 'package:nanoai/core/widgets/navigation/desktop/nano_desktop_workspace_provider.dart';
import 'package:nanoai/core/widgets/navigation/desktop/nano_universal_desktop_navigation.dart';

/// Reproduce la jerarquía de producción donde el panel es hermano del router.
void main() {
  testWidgets(
    'El menú lateral abre destinos y Escape conserva la ruta de PC',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1400, 860);
      addTearDown(tester.view.reset);
      final store = ProviderContainer();
      final router = GoRouter(
        initialLocation: '/chat',
        routes: [
          GoRoute(
            path: '/chat',
            builder: (_, _) => const Text('Chat principal'),
          ),
        ],
      );
      try {
        store.read(nanoDesktopWorkspaceProvider.notifier).togglePane();
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: store,
            child: MaterialApp.router(
              theme: AppTheme.dark,
              routerConfig: router,
              builder: (_, child) => Overlay.wrap(
                child: Material(
                  child: NanoUniversalDesktopNavigation(
                    router: router,
                    child: child!,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final add = find.byTooltip('Abrir otra herramienta en pestaña');
        final item = find.widgetWithText(
          PopupMenuItem<DesktopWorkspaceTool>,
          'Inicio',
        );
        await tester.tap(add);
        await tester.pumpAndSettle();
        expect(item, findsOneWidget);
        expect(find.bySemanticsLabel('Separador de paneles'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(item, findsNothing);
        await tester.tap(add);
        await tester.pumpAndSettle();
        await tester.tap(item);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          store.read(nanoDesktopWorkspaceProvider).activeTab,
          DesktopWorkspaceTool.dashboard,
        );
        expect(find.byTooltip('Cerrar Inicio'), findsOneWidget);
        expect(find.text('Chat principal'), findsOneWidget);
        expect(router.routeInformationProvider.value.uri.path, '/chat');
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        router.dispose();
        store.dispose();
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
