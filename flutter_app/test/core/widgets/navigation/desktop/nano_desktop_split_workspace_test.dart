// QUÉ HACE: Verifica transiciones y adaptación del workspace dividido Windows.
// CÓMO FUNCIONA: Monta el widget real y acciona su provider con anchos de PC y compacto.
// POR QUÉ: Cubre pestañas y paneles que las auditorías visuales generales no montan.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/theme/app_theme.dart';
import 'package:nanoai/core/widgets/navigation/desktop/nano_desktop_split_workspace.dart';
import 'package:nanoai/core/widgets/navigation/desktop/nano_desktop_workspace_provider.dart';

final _windows = TargetPlatformVariant.only(TargetPlatform.windows);

/// Cubre cambios reales de pestaña, paralelo y cierre en el provider desktop.
void main() {
  test('El provider mantiene herramientas paralelas sin duplicarlas', () {
    final notifier = NanoDesktopWorkspaceNotifier();

    notifier.togglePane();
    expect(notifier.state.isOpen, isTrue);
    expect(
      notifier.showParallelPane(DesktopWorkspaceTool.browser, maxPanes: 2),
      isTrue,
    );
    expect(notifier.state.parallelTools, [DesktopWorkspaceTool.browser]);
    expect(
      notifier.showParallelPane(DesktopWorkspaceTool.browser, maxPanes: 3),
      isFalse,
    );

    notifier.closeParallelPane(DesktopWorkspaceTool.browser);
    expect(notifier.state.openTabs, contains(DesktopWorkspaceTool.browser));
    notifier.closeTab(DesktopWorkspaceTool.chat);
    expect(notifier.state.activeTab, DesktopWorkspaceTool.browser);
  });

  test('El provider admite cuatro paneles y respeta el límite disponible', () {
    final notifier = NanoDesktopWorkspaceNotifier();
    notifier.togglePane();
    for (final tool in [
      DesktopWorkspaceTool.browser,
      DesktopWorkspaceTool.whatsapp,
      DesktopWorkspaceTool.documents,
    ]) {
      expect(notifier.showParallelPane(tool, maxPanes: 4), isTrue);
    }

    expect(notifier.state.parallelTools, [
      DesktopWorkspaceTool.browser,
      DesktopWorkspaceTool.whatsapp,
      DesktopWorkspaceTool.documents,
    ]);
    expect(
      notifier.showParallelPane(DesktopWorkspaceTool.models, maxPanes: 4),
      isFalse,
    );
  });

  testWidgets(
    'El split desktop muestra estado útil si Chat ya es la vista principal',
    variant: _windows,
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const NanoDesktopSplitWorkspace(
              primary: Text('Dashboard'),
              primaryTool: DesktopWorkspaceTool.chat,
            ),
          ),
        ),
      );
      expect(find.text('Dashboard'), findsOneWidget);

      container.read(nanoDesktopWorkspaceProvider.notifier).togglePane();
      await tester.pumpAndSettle();

      expect(
        find.text('Esta herramienta ya está abierta en el panel principal.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Arrastrar al panel no duplica una herramienta ya abierta en el primario',
    variant: _windows,
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(nanoDesktopWorkspaceProvider.notifier);
      notifier.togglePane();
      notifier.openTool(DesktopWorkspaceTool.settings);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(
              body: NanoDesktopSplitWorkspace(
                primary: Text('Chat principal'),
                primaryTool: DesktopWorkspaceTool.chat,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final panelTarget = find
          .byWidgetPredicate(
            (widget) => widget is DragTarget<DesktopWorkspaceTool>,
          )
          .last;
      await tester.drag(
        find.byTooltip('Arrastra Chat IA al panel para verla en paralelo'),
        tester.getCenter(panelTarget),
      );
      await tester.pumpAndSettle();

      expect(
        container.read(nanoDesktopWorkspaceProvider).parallelTools,
        isEmpty,
      );
      expect(
        find.text('Esta herramienta ya está abierta en el panel principal.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'El panel se oculta debajo del ancho desktop y vuelve al ampliarlo',
    variant: _windows,
    (tester) async {
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(nanoDesktopWorkspaceProvider.notifier).togglePane();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const NanoDesktopSplitWorkspace(
              primary: Text('Dashboard'),
              primaryTool: DesktopWorkspaceTool.chat,
            ),
          ),
        ),
      );
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Separador de paneles'), findsNothing);

      tester.view.physicalSize = const Size(1440, 900);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp('Separador de paneles')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
