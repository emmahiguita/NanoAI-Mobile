part of 'app_router.dart';

/// Declara pantallas independientes de las ramas del dock.
List<GoRoute> _nanoStandaloneRoutes() => [
  // /charm → Modo Nano Charm / Portal (ciclo de vida evolutivo ultraligero)
  GoRoute(
    path: '/charm',
    pageBuilder: (_, state) => nanoRoutePage(state, const NanoCharmScreen()),
  ),
  // /chat → Chat IA con Modelos y Terminal integrada opcional (?terminal=1&cmd=...)
  GoRoute(
    path: '/chat',
    pageBuilder: (_, state) => nanoRoutePage(
      state,
      ChatScreen(
        startVoiceMode: state.uri.queryParameters['voice'] == '1',
        openTerminalOnStart: state.uri.queryParameters['terminal'] == '1',
        initialTerminalCommand: state.uri.queryParameters['cmd'],
      ),
    ),
  ),
  // /desktop → pantalla de lanzamiento (solo Android: instala + arranca Xvnc + espera TCP)
  GoRoute(
    path: '/desktop',
    pageBuilder: (_, state) => nanoRoutePage(
      state,
      defaultTargetPlatform != TargetPlatform.android
          ? const _IosDesktopUnavailable()
          : const DesktopLaunchScreen(),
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
  // /whatsapp-web → cliente real de WhatsApp Web embebido (WebView2 en escritorio)
  GoRoute(
    path: '/whatsapp-web',
    pageBuilder: (_, state) =>
        nanoRoutePage(state, const WhatsAppWebScreen()),
  ),
  // /automation/bot-studio → Estudio de bots especializados
  GoRoute(
    path: '/automation/bot-studio',
    pageBuilder: (_, state) => nanoRoutePage(state, const BotStudioScreen()),
  ),
  // /automation/skills-mcp → Hub visual de MCP, Skills y Grafo Vivo
  GoRoute(
    path: '/automation/skills-mcp',
    pageBuilder: (_, state) => nanoRoutePage(state, const McpSkillsHubScreen()),
  ),
  // /document-studio → Escáner documental IA (OCR local, recibos, división de gastos)
  GoRoute(
    path: '/document-studio',
    pageBuilder: (_, state) =>
        nanoRoutePage(state, const DocumentStudioScreen(), expressiveSlide: true),
  ),
  // /video-studio → edición de video local con FFmpeg (escritorio)
  GoRoute(
    path: '/video-studio',
    pageBuilder: (_, state) =>
        nanoRoutePage(state, const VideoStudioScreen(), expressiveSlide: true),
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
  // /desktop/vnc → cliente RFB real (solo Android; ?port=5901)
  GoRoute(
    path: '/desktop/vnc',
    redirect: (_, _) =>
        defaultTargetPlatform != TargetPlatform.android ? '/desktop' : null,
    pageBuilder: (_, state) => nanoRoutePage(
      state,
      VncScreen(
        port: int.tryParse(state.uri.queryParameters['port'] ?? '') ?? 5901,
      ),
      expressiveSlide: true,
    ),
  ),
];

/// Explica la capacidad ausente sin arrancar el entorno Android ni sondear Xvnc.
class _IosDesktopUnavailable extends StatelessWidget {
  const _IosDesktopUnavailable();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Escritorio Linux')),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Text(
            'El escritorio Linux integrado está disponible en Android.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ),
    ),
  );
}
