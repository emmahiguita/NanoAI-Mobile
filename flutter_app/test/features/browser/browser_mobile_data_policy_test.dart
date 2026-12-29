// browser_mobile_data_policy_test.dart — Pruebas de política en datos móviles (4G/5G).
//
// QUÉ HACE:
// Verifica de forma determinista que el navegador funciona completo sobre datos móviles
// sin forzar `LOAD_CACHE_ELSE_NETWORK` ni bloquear fuentes/GIFs cuando el usuario no
// activó `Ahorro de datos`.
//
// CÓMO FUNCIONA:
// Evalúa `BrowserRequestBlocker`, `BrowserDataSaverBlocker` y
// `BrowserSecurityFirewall.createWebViewSettings` con `currentMetered = true` y
// simula eventos del canal nativo `com.nanoai/network_metered` (Android e iOS).
//
// POR QUÉ EXISTE:
// Impide regresiones donde cambiar de Wi-Fi a 4G/5G rompa fuentes, SPAs o caché web.
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/browser/application/browser_network_policy_guard.dart';
import 'package:nanoai/features/browser/infrastructure/browser_data_saver_blocker.dart';
import 'package:nanoai/features/browser/infrastructure/browser_request_blocker.dart';
import 'package:nanoai/features/browser/infrastructure/browser_security_firewall.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    BrowserNetworkPolicyGuard.currentMetered = false;
  });

  group('Política de datos móviles (Android + iOS)', () {
    test('NO fuerza LOAD_CACHE_ELSE_NETWORK cuando dataSaver no está activo', () {
      BrowserNetworkPolicyGuard.currentMetered = true;
      final normal = BrowserSecurityFirewall.createWebViewSettings(
        dataSaver: false,
      );
      expect(normal.cacheMode, equals(CacheMode.LOAD_DEFAULT));

      final explicitSaver = BrowserSecurityFirewall.createWebViewSettings(
        dataSaver: true,
      );
      expect(explicitSaver.cacheMode, equals(CacheMode.LOAD_CACHE_ELSE_NETWORK));
    });

    test('permite fuentes y GIFs en celular con dataSaver=false y los bloquea con dataSaver=true', () {
      BrowserNetworkPolicyGuard.currentMetered = true;
      final fontReq = WebResourceRequest(
        url: WebUri('https://example.com/assets/inter.woff2'),
        isForMainFrame: false,
        method: 'GET',
        headers: const {'sec-fetch-dest': 'font'},
      );
      final gifReq = WebResourceRequest(
        url: WebUri('https://example.com/media/preview.gif'),
        isForMainFrame: false,
        method: 'GET',
      );

      final fontNormal = BrowserRequestBlocker.intercept(
        fontReq,
        pageUrl: 'https://example.com',
        enabled: true,
        dataSaver: false,
        onBlocked: () {},
      );
      final gifNormal = BrowserRequestBlocker.intercept(
        gifReq,
        pageUrl: 'https://example.com',
        enabled: true,
        dataSaver: false,
        onBlocked: () {},
      );
      expect(fontNormal, isNull);
      expect(gifNormal, isNull);

      final fontSaved = BrowserDataSaverBlocker.intercept(
        fontReq,
        uri: fontReq.url.uriValue,
        dataSaver: true,
        musicMode: false,
      );
      final gifSaved = BrowserDataSaverBlocker.intercept(
        gifReq,
        uri: gifReq.url.uriValue,
        dataSaver: true,
        musicMode: false,
      );
      expect(fontSaved?.statusCode, equals(204));
      expect(gifSaved?.statusCode, equals(204));
    });

    test('permite streams de googlevideo incluso con ahorro activo', () {
      final videoReq = WebResourceRequest(
        url: WebUri('https://rr1---sn.googlevideo.com/videoplayback?mime=audio/mp4'),
        isForMainFrame: false,
        method: 'GET',
      );
      final res = BrowserDataSaverBlocker.intercept(
        videoReq,
        uri: videoReq.url.uriValue,
        dataSaver: true,
        musicMode: true,
      );
      expect(res, isNull);
    });

    test('BrowserNetworkPolicyGuard lee payload celular con epoch (paridad Android/iOS)', () async {
      const channel = MethodChannel('com.nanoai/network_metered');
      const events = MethodChannel('com.nanoai/network_metered_events');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getNetworkPolicy') {
          return <String, dynamic>{
            'isMetered': true,
            'isCellular': true,
            'isWifi': false,
            'online': true,
            'epoch': 3,
          };
        }
        return false;
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(events, (_) async => null);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(events, null);
      });

      container.read(browserNetworkPolicyProvider);
      for (var i = 0; i < 20; i++) {
        if (container.read(browserNetworkPolicyProvider).epoch == 3) break;
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      final state = container.read(browserNetworkPolicyProvider);
      expect(state.isMetered, isTrue);
      expect(state.isCellular, isTrue);
      expect(state.isWifi, isFalse);
      expect(state.online, isTrue);
      expect(state.epoch, equals(3));
      expect(BrowserNetworkPolicyGuard.currentMetered, isTrue);
    });
  });
}
