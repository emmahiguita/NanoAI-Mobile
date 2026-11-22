/// Dominios funcionales del agente Nano para particionar el catálogo de herramientas.
///
/// Principio Cactus/Needle: los modelos SLM pequeños (~8-29MB) reducen drásticamente
/// su precisión si se exponen a catálogos masivos. Este enum permite filtrar
/// el catálogo a un subconjunto estricto de 4 a 8 herramientas especializadas.
enum NanoIntentDomain {
  /// Mensajería universal: WhatsApp, Telegram, Instagram Direct, Messenger, SMS.
  messaging,

  /// Control de interfaz Android: clicks, taps, accesibilidad, selectores, volumen.
  android,

  /// Navegación web: InAppWebView, scraping, fetch HTTP, SIATA radar.
  browser,

  /// Entorno de comandos: Shell local, Linux PTY, BusyBox/toybox.
  terminal,

  /// Diagnóstico del sistema: batería, alarmas, estado de permisos y hardware.
  system,

  /// Conversación general o razonamiento profundo que requiere LLM (LiteRT/Cloud).
  generalLlm,
}

extension NanoIntentDomainCatalog on NanoIntentDomain {
  /// Herramientas asociadas al dominio para suministrar al esquema de Needle.
  List<String> get toolIdentifiers {
    switch (this) {
      case NanoIntentDomain.messaging:
        return const [
          'whatsapp.send_message',
          'whatsapp.open_chat',
          'whatsapp.share_file',
          'telegram.send_message',
          'telegram.open_chat',
          'telegram.share_file',
          'messenger.send_message',
          'messenger.open_chat',
          'messenger.share_file',
          'instagram.send_message',
          'instagram.open_chat',
          'instagram.share_file',
        ];
      case NanoIntentDomain.android:
        return const [
          'tap',
          'write',
          'swipe',
          'scroll',
          'back',
          'home',
          'launch_app',
          'screen',
        ];
      case NanoIntentDomain.browser:
        return const [
          'open_url',
          'fetch_web',
          'search_knowledge',
          'browser.inspect_dom',
          'browser.click',
        ];
      case NanoIntentDomain.terminal:
        return const [
          'linux.run',
          'linux.readFile',
          'linux.writeFile',
          'linux.list',
        ];
      case NanoIntentDomain.system:
        return const [
          'device_state',
          'device.set_alarm',
          'dev.diagnostics',
          'notifications',
          'open_system',
        ];
      case NanoIntentDomain.generalLlm:
        return const [];
    }
  }
}
