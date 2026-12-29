import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/browser/application/browser_surface_notifier.dart';
import 'package:nanoai/features/browser/application/browser_webview_registry.dart';

void main() {
  group('Browser native surface persistence', () {
    test('reuses one keep-alive identity for the same tab', () {
      final registry = BrowserWebViewRegistry();

      final first = registry.keepAliveFor('tab-a');
      final second = registry.keepAliveFor('tab-a');
      final other = registry.keepAliveFor('tab-b');

      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        // En escritorio se retorna null intencionalmente (evita crash WebMessageChannel en WebView2).
        expect(first, isNull);
        expect(second, isNull);
        expect(other, isNull);
      } else {
        expect(identical(first, second), isTrue);
        expect(identical(first, other), isFalse);
      }
    });

    test('allows only one presentation host at a time', () {
      final notifier = BrowserSurfaceNotifier();

      expect(notifier.state, BrowserSurfaceHost.embedded);
      notifier.showFullscreen();
      expect(notifier.state, BrowserSurfaceHost.fullscreen);
      notifier.showEmbedded();
      expect(notifier.state, BrowserSurfaceHost.embedded);
    });
  });
}
