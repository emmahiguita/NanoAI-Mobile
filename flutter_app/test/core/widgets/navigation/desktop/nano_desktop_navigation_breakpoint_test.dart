// QUÉ HACE: Verifica que el rail universal sobreviva al redimensionado de escritorio.
// CÓMO FUNCIONA: Contrasta Windows nativo, móvil Android y el umbral web de 1080 px.
// POR QUÉ: Evita que una ventana PC estrecha cambie inesperadamente al shell móvil.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/theme/app_theme.dart';
import 'package:nanoai/core/theme/nano_breakpoint.dart';
import 'package:nanoai/core/widgets/navigation/desktop/nano_desktop_nav_rail.dart';
import 'package:nanoai/core/widgets/navigation/desktop/nano_universal_desktop_navigation.dart';

final _windows = TargetPlatformVariant.only(TargetPlatform.windows);

void main() {
  test('La detección conserva chrome móvil y rail por plataforma', () {
    expect(
      NanoBreakpoints.usesDesktopChrome(
        width: 1024,
        isWeb: false,
        platform: TargetPlatform.windows,
      ),
      isTrue,
    );
    expect(
      NanoBreakpoints.usesDesktopChrome(
        width: 1024,
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      isFalse,
    );
    expect(
      NanoBreakpoints.usesDesktopChrome(
        width: 1440,
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      isTrue,
    );
  });

  testWidgets(
    'Windows conserva el rail al cruzar los anchos compactos y grandes',
    variant: _windows,
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/dashboard',
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (_, _) => const Scaffold(body: Text('Dashboard PC')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: AppTheme.dark,
            routerConfig: router,
            builder: (context, child) => Overlay.wrap(
              child: NanoUniversalDesktopNavigation(
                router: router,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final size in [
        const Size(720, 640),
        const Size(900, 720),
        const Size(1024, 720),
        const Size(1079, 720),
        const Size(1080, 720),
        const Size(1600, 900),
        const Size(2560, 1440),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(
          find.byType(NanoDesktopNavRail),
          findsOneWidget,
          reason: '$size',
        );
        expect(find.text('Dashboard PC'), findsOneWidget, reason: '$size');
        expect(tester.takeException(), isNull, reason: '$size');
      }
    },
  );
}
