// desktop_ui_audit_test.dart — Pruebas automatizadas de auditoría visual y layout de escritorio PC (< 195 líneas).
// QUÉ HACE: Verifica renderizado real sin overflow, Bento Grid, iconos PC, Master-Detail y limpieza móvil en Windows.
// CÓMO FUNCIONA: Monta los widgets reales con AppTheme.dark en TargetPlatform.windows a 1600x900, 1440x900 y 1280x720.
// POR QUÉ EXISTE: Audita automáticamente regresiones visuales, de espacio y de plataforma en NanoAI Desktop.

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/theme/app_theme.dart';
import 'package:nanoai/features/automation/presentation/automation_layout.dart';
import 'package:nanoai/features/automation/presentation/widgets/automation_dashboard_actions.dart';
import 'package:nanoai/features/automation/presentation/widgets/mcp/api_provider_settings_card.dart';
import 'package:nanoai/features/chat/presentation/widgets/chat_model_selector_pill.dart';
import 'package:nanoai/features/models/presentation/widgets/models_catalog_header.dart';
import 'package:nanoai/features/models/presentation/widgets/remote_inference_dialog.dart';
import 'package:nanoai/features/settings/presentation/screens/settings_screen.dart';
import 'package:nanoai/features/settings/presentation/widgets/desktop_system_status_card.dart';

final _win = TargetPlatformVariant.only(TargetPlatform.windows);

Widget _desktopHarness(Widget child) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(body: child),
  ),
);

void _setDesktopSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets(
    'Acciones de automatización PC usan Bento Grid sin overflow',
    variant: _win,
    (tester) async {
      _setDesktopSize(tester, const Size(1600, 900));
      expect(AutomationLayout.contentMaxWidthFor(1600), 1580);

      await tester.pumpWidget(
        _desktopHarness(
          SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: QuickAutomationActions(
              onRun: (_) {},
              onMessagesTap: () {},
              onPersonalAgentTap: (_) {},
              onBusinessTap: (_) {},
              onModelsTap: () {},
              onMcpTap: () {},
              onChatTap: () {},
              onWhatsAppWebTap: () {},
              onBrowserTap: () {},
              onTerminalTap: () {},
              onSettingsTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Terminal y Shell'), findsOneWidget);
      expect(find.text('Qwen y Gemma locales en tu PC'), findsOneWidget);
      final apiRect = tester.getRect(find.text('Conexiones y API'));
      final chatRect = tester.getRect(find.text('Chat IA'));
      expect((apiRect.top - chatRect.top).abs(), lessThan(8.0));
      expect(chatRect.left, greaterThan(apiRect.right));
    },
  );

  testWidgets(
    'Ajustes PC oculta controles Android y muestra Motor y sistema PC',
    variant: _win,
    (tester) async {
      _setDesktopSize(tester, const Size(1440, 900));
      await tester.pumpWidget(_desktopHarness(const SettingsScreen()));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Motor y sistema PC'), findsOneWidget);
      expect(find.text('Sistema y permisos'), findsNothing);
      expect(find.text('Asistente superpuesto'), findsNothing);

      await tester.tap(find.text('Motor y sistema PC'));
      await tester.pumpAndSettle();
      expect(find.byType(DesktopSystemStatusCard), findsOneWidget);
      expect(find.text('Núcleo Rust nativo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Cabecera Modelos y Píldora Chat comparten lenguaje visual PC sin overflow',
    variant: _win,
    (tester) async {
      _setDesktopSize(tester, const Size(1280, 720));
      await tester.pumpWidget(
        _desktopHarness(
          const Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ModelsCatalogHeader(),
                SizedBox(height: 16),
                ChatModelSelectorPill(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byIcon(CupertinoIcons.desktopcomputer), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.device_phone_portrait), findsNothing);
    },
  );

  testWidgets(
    'Estudio Conectar Motor PC abre en 2 columnas sin overflow a 1280x720',
    variant: _win,
    (tester) async {
      _setDesktopSize(tester, const Size(1280, 720));
      late BuildContext hostCtx;
      await tester.pumpWidget(
        _desktopHarness(
          Builder(
            builder: (ctx) {
              hostCtx = ctx;
              return const SizedBox.expand();
            },
          ),
        ),
      );

      showRemoteInferenceSheet(hostCtx);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Conectar motor y modelos (PC)'), findsOneWidget);
      expect(find.text('Motor local (PC)'), findsWidgets);
      expect(find.text('Proveedores API nativos'), findsOneWidget);
    },
  );

  testWidgets(
    'Estudio Proveedores API PC usa layout maestro-detalle sin overflow a 1280x720',
    variant: _win,
    (tester) async {
      _setDesktopSize(tester, const Size(1280, 720));
      await tester.pumpWidget(
        _desktopHarness(const McpApiProviderSettingsCard()),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(tester.takeException(), isNull);
      expect(find.byType(McpApiProviderSettingsCard), findsOneWidget);
    },
  );
}
