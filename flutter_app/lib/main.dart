import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'core/widgets/error/nano_error_widget_builder.dart';
import 'core/linux/linux_init.dart';
import 'core/platform/nano_desktop_interaction_layer.dart';
import 'core/providers/app_providers.dart';
import 'core/router/app_router.dart';
import 'core/router/nano_route_policy.dart';
import 'core/network/nano_http_client.dart';
import 'core/performance/nano_device_performance_tier.dart';
import 'core/services/boot_orchestrator.dart';
import 'core/projects/project_registry.dart';
import 'core/services/firebase_service_initializer.dart';
import 'core/services/ios_resource_optimizer.dart';
import 'core/services/nano_runtime_api.dart';
import 'core/services/voice/nano_sherpa_whisper_stt.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/nano_motion.dart';
import 'core/theme/design_tokens.dart';
import 'core/theme/nano_universal_typography.dart';
import 'core/widgets/navigation/nano_universal_drawer_overlay.dart';
import 'core/widgets/navigation/desktop/nano_universal_desktop_navigation.dart';
import 'features/automation/headless/automation_headless_runner.dart';
import 'features/automation/application/automation_coordinator_provider.dart'
    show notificationEventRouterProvider, timeTickSchedulerProvider;
import 'features/automation/engine/scheduling/notification_event_router.dart';
import 'features/chat/nano_everywhere/nano_floating_wrapper.dart';
import 'features/chat/nano_everywhere/nano_external_surface.dart';
import 'features/browser/application/browser_audio_service_initializer.dart';
import 'features/browser/application/browser_audio_handler.dart';
import 'features/browser/application/browser_tab_notifier.dart';
import 'features/browser/application/browser_webview_registry.dart';
import 'features/skills/lifecycle/nano_lifecycle_engine.dart';
import 'features/automation/presentation/multimedia_composer/multimedia_composer.dart';

part 'nano_platform_app.dart';

/// Channel used by MainActivity to navigate when the app is already running
/// and Android opens the app from system settings.
const _kNavChannel = MethodChannel('com.nanoai/navigation');

void Function(String prompt)? _onExternalPromptReceived;

late final BrowserAudioHandler audioHandler;

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // `sqflite` solo trae plugin para Android/iOS/macOS. En Windows/Linux el
  // almacén de ciclo de vida necesita la fábrica FFI o `openDatabase` falla.
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  ErrorWidget.builder = buildNanoErrorWidget;
  await NanoDevicePerformanceTier.instance.init();
  IosResourceOptimizer.instance.attach();
  unawaited(FirebaseServiceInitializer.initialize());

  // WA-PROD-01: el MISMO entrypoint sirve a los dos engines. El engine
  // headless del AutomationRuntimeService no tiene Activity: en vez de
  // runApp() corre el bootstrap de automatización (barrera de stores →
  // drenado del inbox durable → RulePipeline intacto).
  // QUÉ: separa engine visible y engine de automatización sin temporizadores.
  // CÓMO: el servicio nativo asigna una ruta privada antes de ejecutar Dart.
  // POR QUÉ: consultar un canal aquí retrasaba el primer frame hasta 1.5 s.
  final initialRoute = binding.platformDispatcher.defaultRouteName;
  if (initialRoute == '/automation-headless') {
    await runAutomationHeadless();
    return;
  }

  final container = ProviderContainer();

  // Crear el controlador local de inmediato; registrar el servicio del SO no
  // debe impedir que Flutter dibuje la primera pantalla.
  audioHandler = BrowserAudioHandler(container);

  // Toda ruta externa de arranque en frío pasa por /session-gate?next=...
  // para validar la sesión antes de abrir la pantalla solicitada.
  final coldStartRoute = initialRoute == '/' ? null : initialRoute;
  final sanitizedColdRoute = coldStartRoute == null
      ? null
      : NanoRoutePolicy.sanitizeExternalRoute(
          coldStartRoute,
          fallback: '/dashboard',
        );
  final gatedInitialRoute = sanitizedColdRoute == null
      ? null
      : (NanoRoutePolicy.isAuthRoute(sanitizedColdRoute)
            ? sanitizedColdRoute
            : '/session-gate?next=${Uri.encodeQueryComponent(sanitizedColdRoute)}');
  AppRouter.init(gatedInitialRoute);

  initializeLinuxDistributions();

  http.runWithClient(
    () => runApp(
      UncontrolledProviderScope(
        container: container,
        child: const NanoPlatformApp(),
      ),
    ),
    NanoHttpClient.create,
  );
  _listenSystemNavigation();
  // El audio es opcional al inicio y se conecta después del primer frame.
  unawaited(initializeBrowserAudioService(audioHandler));
}

/// Warm start: app is already alive and Android asks it to open Settings.
void _listenSystemNavigation() {
  _kNavChannel.setMethodCallHandler((call) async {
    if (call.method == 'openSettings') {
      AppRouter.router.go('/settings');
    } else if (call.method == 'openOwlHub' || call.method == 'openAssistant') {
      NanoFloatingWrapper.expand();
    } else if (call.method == 'openComposer') {
      final routeArg = call.arguments as String?;
      final route = NanoRoutePolicy.sanitizeExternalRoute(
        routeArg,
        fallback: '/automation/messages',
      );
      final uri = Uri.tryParse(route);
      final sender = uri?.queryParameters['sender'];
      final draftText = uri?.queryParameters['draftText'];
      NanoMultimediaNotificationBridge.notifyOpenComposer(
        route: route,
        recipientName: sender,
        initialText: draftText,
      );
      AppRouter.router.go(route);
    } else if (call.method == 'navigate') {
      final route = call.arguments as String?;
      if (route != null && route.isNotEmpty) {
        AppRouter.router.go(
          NanoRoutePolicy.sanitizeExternalRoute(route, fallback: '/dashboard'),
        );
      }
    } else if (call.method == 'submitPrompt') {
      final prompt = call.arguments as String?;
      if (prompt != null && prompt.trim().isNotEmpty) {
        _onExternalPromptReceived?.call(prompt.trim());
      }
    }
  });
  unawaited(_kNavChannel.invokeMethod<void>('ready').catchError((_) {}));
}
