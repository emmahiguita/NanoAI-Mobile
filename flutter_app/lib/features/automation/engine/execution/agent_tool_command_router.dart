part of 'agent_tool_dispatcher.dart';

/// [AgentToolCommandRouter] — Despacho de comandos directos con prefijo `@` (< 199 líneas).
extension AgentToolCommandRouter on AgentToolDispatcher {
  Future<String> _dispatchCommandVerb(
    String verb,
    String rest, {
    String? executionId,
    ExecutionCancellationToken? cancellation,
  }) async {
    final ToolCall? call;
    switch (verb) {
      case 'pantalla' || 'screen':
        call = const ToolCall(tool: 'screen');
      case 'leer' || 'leer_pantalla':
        return _uiHandler.readScreenText();
      case 'resolver' || 'resolve':
        call = ToolCall(tool: 'resolve', selector: rest);
      case 'tap' || 'tocar':
        call = ToolCall(tool: 'tap', selector: rest);
      case 'escribir' || 'write':
        final sep = rest.lastIndexOf(' | ');
        if (sep < 0) {
          return 'Sintaxis: @escribir <texto> | <selector>. Ej: @escribir wifi | editable=true';
        }
        call = ToolCall(
          tool: 'write',
          text: rest.substring(0, sep).trim(),
          selector: rest.substring(sep + 3).trim(),
        );
      case 'back' || 'atras' || 'atrás':
        call = const ToolCall(tool: 'back');
      case 'notificaciones' || 'notifications':
        call = const ToolCall(tool: 'notifications');
      case 'bateria' ||
          'battery' ||
          'dispositivo' ||
          'device_state' ||
          'wifi' ||
          'red':
        return _deviceHandler.deviceState();
      case 'diagnostico' ||
          'diagnóstico' ||
          'diagnostics' ||
          'device.diagnostics' ||
          'device_diagnostics':
        return _diagnosticsHandler.handleCommand(rest);
      case 'git':
        call = ToolCall(
          tool: 'linux.run',
          args: {'command': rest.isEmpty ? 'git status' : 'git $rest'},
        );
      case 'linux':
        if (rest.isEmpty) {
          return 'Sintaxis: @linux <comando>. Ejemplo: @linux python --version';
        }
        call = ToolCall(tool: 'linux.run', args: {'command': rest});
      case 'agy' || 'antigravity':
        if (rest.trim().isEmpty) {
          return 'Sintaxis: @agy <instrucción>. Ejecuta Antigravity CLI en modo headless sobre NanoShell.';
        }
        call = ToolCall(tool: 'linux.agy', text: rest.trim());
      case 'dom' || 'inspect_dom':
        call = const ToolCall(tool: 'browser.inspect_dom');
      case 'fill' || 'fill_form':
        final sep = rest.indexOf(' | ');
        if (sep < 0) {
          return 'Sintaxis: @fill <selector> | <valor>. Ej: @fill input[name="q"] | Nano AI';
        }
        call = ToolCall(
          tool: 'browser.fill_form',
          selector: rest.substring(0, sep).trim(),
          text: rest.substring(sep + 3).trim(),
        );
      case 'click' || 'browser_click':
        if (rest.trim().isEmpty) {
          return 'Sintaxis: @click <selector_o_texto>. Ej: @click Buscar';
        }
        call = ToolCall(tool: 'browser.click', selector: rest.trim());
      case 'home' || 'inicio':
        call = const ToolCall(tool: 'home');
      case 'recents' || 'recientes':
        call = const ToolCall(tool: 'recents');
      case 'sombra':
        call = const ToolCall(tool: 'open_notifications');
      case 'quick_settings' || 'ajustes_rapidos':
        call = const ToolCall(tool: 'open_quick_settings');
      case 'capacidades' || 'capabilities' || 'resumen':
        return _deviceHandler.runCapabilitiesReport();
      case 'escuchar' || 'voz':
        return _deviceHandler.listenVoice();
      case 'habla':
        return _deviceHandler.speak(rest);
      case 'conceder':
        return _deviceHandler.runGrantPermission(rest);
      case 'conceder_accessibility':
        return _deviceHandler.runGrantPermission('accessibility');
      case 'conceder_notificaciones':
        return _deviceHandler.runGrantPermission('notificaciones');
      case 'conceder_archivos':
        return _deviceHandler.runGrantPermission('archivos');
      case 'conceder_runtime':
        return _deviceHandler.runGrantPermission('runtime');
      case 'conceder_shizuku':
        return _shizukuHandler.grantShizuku();
      case 'responder' || 'reply':
        return _notificationHandler.respond(rest);
      case 'cuenta' || 'mi_cuenta' || 'google_account':
        return _webHandler.getGoogleAccountInfo();
      case 'ip' || 'mi_ip':
        return _webHandler.fetchIp();
      case 'web' || 'fetch':
        return _webHandler.fetchWeb(rest);
      case 'url' || 'navegar':
        final u = rest.trim();
        if (u.isEmpty) {
          return 'Sintaxis: @url <enlace>. Ej: @url https://google.com';
        }
        final full = u.startsWith('http://') || u.startsWith('https://')
            ? u
            : 'https://$u';
        return _webHandler.openUrl(full);
      case 'buscar' || 'google' || 'search':
        return _webHandler.searchKnowledge(rest);
      case 'abrir' || 'launch' || 'launch_app':
        return _deviceHandler.handleOpenAppCommand(
          rest,
          runGuarded: runToolGuarded,
          executionId: executionId,
          cancellation: cancellation,
        );
      case 'mcp':
        return _mcpHandler.handleMcpCommand(
          rest,
          runGuarded: runToolGuarded,
          executionId: executionId,
          cancellation: cancellation,
        );
      case 'gemini':
        return _browserAgentHandler.handleCommand(
          rest.isNotEmpty ? '@gemini $rest' : '@gemini .',
        );
      case 'gpt' || 'chatgpt':
        return _browserAgentHandler.handleCommand(
          rest.isNotEmpty ? '@chatgpt $rest' : '@chatgpt .',
        );
      case 'deepseek':
        return _browserAgentHandler.handleCommand(
          rest.isNotEmpty ? '@deepseek $rest' : '@deepseek .',
        );
      case 'claude':
        return _browserAgentHandler.handleCommand(
          rest.isNotEmpty ? '@claude $rest' : '@claude .',
        );
      case 'browser_ai':
        return _browserAgentHandler.handleCommand(
          rest.isNotEmpty ? '@browser_ai $rest' : '@browser_ai .',
        );
      case 'whatsapp' || 'wpp':
        return _whatsAppHandler.handleCommand(rest, cancellation: cancellation);
      case 'telegram' || 'tg':
        return _universalMessagingHandler.handleCommand(
          rest,
          defaultPackage: 'org.telegram.messenger',
          appName: 'Telegram',
        );
      case 'messenger' || 'fb' || 'facebook':
        return _universalMessagingHandler.handleCommand(
          rest,
          defaultPackage: 'com.facebook.orca',
          appName: 'Messenger',
        );
      case 'contactos' || 'contacts':
        return _whatsAppHandler.listContacts(
          ToolCall(tool: 'whatsapp.contacts', args: {'query': rest}),
        );
      case 'alarma' || 'alarm' || 'despertador':
        return _alarmHandler.handleCommand(rest);
      case 'inspeccionar' || 'inspect' || 'inspect_app':
        return _appInspectorHandler.handleCommand(rest);
      case 'adb':
        return _adbHandler.handleCommand(rest);
      case 'benchmark' || 'run_benchmark':
        return _benchmarkHandler.runBenchmark();
      default:
        return 'Comando desconocido "@$verb". Disponibles: @linux <comando>, @git, @agy <prompt>, @dom, @fill <selector> | <valor>, @click <selector>, @benchmark, @diagnostico, @inspeccionar <app>, @adb, @alarma, @whatsapp, @contactos, @ip, @gemini, @gpt, @deepseek, @claude, @web <url>, @url <enlace>, @buscar <consulta>, @abrir <app>, @mcp, @pantalla, @leer_pantalla, @resolver, @tap, @escribir.';
    }
    return (await runToolGuarded(
      call,
      humanInitiated: true,
      executionId: executionId,
      cancellation: cancellation,
    )).feedback;
  }
}
