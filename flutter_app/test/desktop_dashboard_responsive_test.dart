// QUÉ HACE: Comprueba que el Dashboard real desktop conserva el layout al redimensionar.
// CÓMO FUNCIONA: Mantiene Riverpod estable y prueba tamaños de ventana y de panel dividido.
// POR QUÉ: El inicio debe adaptarse a columnas compactas sin overflow ni timers colgados.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/theme/app_theme.dart';
import 'package:nanoai/features/dashboard/presentation/screens/dashboard_screen.dart';

void main() {
  testWidgets(
    'Dashboard PC no desborda al cambiar resolución',
    (tester) async {
      final container = ProviderContainer();
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      try {
        tester.view.physicalSize = const Size(1600, 900);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.dark,
              home: const Scaffold(body: DashboardScreen()),
            ),
          ),
        );
        for (final size in [
          const Size(1600, 900),
          const Size(1280, 720),
          const Size(1024, 720),
          const Size(560, 900),
          const Size(480, 800),
        ]) {
          tester.view.physicalSize = size;
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.byType(DashboardScreen), findsOneWidget, reason: '$size');
          expect(tester.takeException(), isNull, reason: '$size');
        }
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        container.dispose();
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
