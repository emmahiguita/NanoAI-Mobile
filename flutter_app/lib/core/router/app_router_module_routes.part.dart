part of 'app_router.dart';

/// Declara pantallas independientes de las ramas del dock.
List<GoRoute> _nanoStandaloneRoutes() => [
  // /chat → Chat IA con Modelos
  GoRoute(
    path: '/chat',
    pageBuilder: (_, state) => nanoRoutePage(state, const ChatScreen()),
  ),
  // /browser → Navegador Web Real integrado de Nano AI
  GoRoute(
    path: '/browser',
    pageBuilder: (context, state) {
      final url = state.uri.queryParameters['url'];
      return nanoRoutePage(state, BrowserScreen(initialUrl: url));
    },
  ),
  // /desktop → pantalla de lanzamiento (instala + arranca Xvnc + espera TCP)
  GoRoute(
    path: '/desktop',
    pageBuilder: (_, state) => nanoRoutePage(
      state,
      const DesktopLaunchScreen(),
      expressiveSlide: true,
    ),
  ),
  // /automation/messages → responder mensajes (función de usuario, no Dev)
  GoRoute(
    path: '/automation/messages',
    pageBuilder: (_, state) {
      final nanoAction = state.uri.queryParameters['nano_action'];
      final sender = state.uri.queryParameters['sender'];
      final draftText = state.uri.queryParameters['draftText'];
      final draftId = state.uri.queryParameters['draftId'];
      if (nanoAction == 'open_composer') {
        NanoMultimediaNotificationBridge.notifyOpenComposer(
          route: '/automation/messages',
          recipientName: sender,
          initialText: draftText,
        );
      } else if (nanoAction == 'open_chat' ||
          (sender != null && sender.isNotEmpty)) {
        NanoMultimediaNotificationBridge.notifyOpenChat(
          route: '/automation/messages',
          sender: sender ?? '',
          draftText: draftText,
          draftId: draftId,
        );
      }
      return nanoRoutePage(state, const AutomationMessagesScreen());
    },
  ),
  // /automation/whatsapp-onboarding → checklist y activación guiada
  GoRoute(
    path: '/automation/whatsapp-onboarding',
    pageBuilder: (_, state) =>
        nanoRoutePage(state, const WhatsAppOnboardingScreen()),
  ),
  // /automation/skills-mcp → Hub visual de MCP, Skills y Grafo Vivo
  GoRoute(
    path: '/automation/skills-mcp',
    pageBuilder: (_, state) => nanoRoutePage(state, const McpSkillsHubScreen()),
  ),
  // /business → Hub comercial completo de Nano Negocio (Capa 3)
  GoRoute(
    path: '/promotions',
    pageBuilder: (_, state) =>
        nanoRoutePage(state, const NanoPromotionsHubScreen()),
  ),
  GoRoute(
    path: '/business',
    pageBuilder: (_, state) => nanoRoutePage(
      state,
      NanoBusinessScreen(
        initialTabIndex:
            int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0,
      ),
    ),
  ),
  GoRoute(
    path: '/desktop/audit',
    pageBuilder: (_, state) =>
        nanoRoutePage(state, const DesktopAuditScreen(), expressiveSlide: true),
  ),
  // /desktop/vnc → cliente RFB real (requiere el puerto activo; ?port=5901)
  GoRoute(
    path: '/desktop/vnc',
    pageBuilder: (_, state) => nanoRoutePage(
      state,
      VncScreen(
        port: int.tryParse(state.uri.queryParameters['port'] ?? '') ?? 5901,
      ),
      expressiveSlide: true,
    ),
  ),
];
