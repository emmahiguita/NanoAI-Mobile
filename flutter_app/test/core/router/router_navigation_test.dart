import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/router/app_router.dart';
import 'package:nanoai/core/theme/app_theme.dart';

void main() {
  testWidgets('Navegación directa a /models y ramas con AppRouter', (tester) async {
    AppRouter.init('/chat');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: ProviderContainer(),
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: AppRouter.router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    AppRouter.router.go('/models');
    await tester.pumpAndSettle();

    expect(find.text('Explorar por función'), findsOneWidget);
  });
}
