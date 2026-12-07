// desktop_unified_workspace_test.dart — Pruebas de workspace, navegación y mapa meteorológico desktop.
// QUÉ HACE: Valida NanoDesktopNavRail, NanoNavDrawerContent, ChatDesktopTerminalPane y capas reales del mapa.
// CÓMO FUNCIONA: Monta widgets reales de escritorio a 1440x900 en TargetPlatform.windows sin overflow.
// POR QUÉ EXISTE: Garantiza que la consolidación Chat+Terminal sin redundancia de Modelos opere sin regresiones.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/theme/app_theme.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/navigation/desktop/nano_desktop_nav_rail.dart';
import 'package:nanoai/core/widgets/navigation/desktop/nano_desktop_workspace_provider.dart';
import 'package:nanoai/core/widgets/navigation/nano_destination.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_drawer_content.dart';
import 'package:nanoai/features/chat/presentation/widgets/chat_composer_quick_prompts.dart';
import 'package:nanoai/features/chat/presentation/widgets/chat_gpt_drawer.dart';
import 'package:nanoai/features/chat/presentation/widgets/nano_siata_map_script.dart';

final _win = TargetPlatformVariant.only(TargetPlatform.windows);

void main() {
  testWidgets(
    'Rail PC sin pestaña Terminal redundante y Drawer Cupertino sin overflow',
    variant: _win,
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/dashboard',
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => Scaffold(
              body: Row(
                children: [
                  NanoDesktopNavRail(
                    selected: NanoDestination.automation,
                    onSelectDestination: (_) {},
                  ),
                  SizedBox(
                    width: 300,
                    child: SingleChildScrollView(
                      child: NanoNavDrawerContent(
                        selected: null,
                        location: '/dashboard',
                        onDestinationSelected: (_) {},
                        onCloseMenu: () {},
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(tester.takeException(), isNull);
      expect(
        find.byTooltip('Chat IA (Ctrl+2) · Arrastra al espacio de trabajo'),
        findsOneWidget,
      );
      expect(
        find.byTooltip('Modelos (Ctrl+3) · Arrastra al espacio de trabajo'),
        findsOneWidget,
      );
      expect(
        find.byTooltip('Ajustes (Ctrl+4) · Arrastra al espacio de trabajo'),
        findsOneWidget,
      );
      for (final tool in DesktopWorkspaceTool.values) {
        expect(
          find.byTooltip(
            RegExp(
              '^${RegExp.escape(tool.label)}.*Arrastra al espacio de trabajo',
            ),
          ),
          findsOneWidget,
          reason: '${tool.label} debe poder acoplarse al workspace.',
        );
      }
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Draggable<DesktopWorkspaceTool>,
        ),
        findsNWidgets(DesktopWorkspaceTool.values.length),
      );
      expect(find.byIcon(Icons.terminal_rounded), findsNothing);
    },
  );

  test(
    'Mapa meteorológico usa satélite Esri y activa respaldo tras errores de tiles',
    () {
      final script = NanoSiataMapScript.build(
        lat: 6.2442,
        lon: -75.5812,
        acc: 50,
        hasLocationFix: true,
        safeQuery: '',
      );
      expect(script.contains('/World_Imagery/MapServer/tile/'), isTrue);
      expect(
        script.contains('/World_Dark_Gray_Reference/MapServer/tile/'),
        isTrue,
      );
      expect(script.contains('if(++satErrs===4&&!usingFallback)'), isTrue);
      expect(script.contains('api.rainviewer.com'), isTrue);
    },
  );

  testWidgets(
    'Chat Desktop adapta Quick Prompts a PC y limpia footer/lectura del Drawer',
    variant: _win,
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      String? tappedPrompt;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: Column(
                children: [
                  ChatComposerQuickPrompts(
                    colors: const NanoDarkColors(),
                    onPromptSelected: (p) => tappedPrompt = p,
                  ),
                  Expanded(
                    child: ChatGptDrawer(
                      showModelOptions: false,
                      onRestoreConversation: (_) {},
                      onOpenReadingMode: () {},
                      onExportPdf: () {},
                      onExportMarkdown: () {},
                      onClearChat: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(tester.takeException(), isNull);
      expect(find.text('Estado PC'), findsOneWidget);
      expect(find.text('Estado hardware'), findsNothing);
      await tester.tap(find.text('Estado PC'));
      expect(tappedPrompt, contains('PC'));
      expect(tappedPrompt, isNot(contains('teléfono')));
      // En escritorio (>= 1080 px) el drawer omite pie redundante y Modo lectura.
      expect(find.text('Nano Chat'), findsNothing);
      expect(find.text('Modo lectura'), findsNothing);
    },
  );
}
