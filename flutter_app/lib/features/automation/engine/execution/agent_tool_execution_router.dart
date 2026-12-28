// agent_tool_execution_router.dart — Enrutador general de herramientas gobernadas.
// QUÉ HACE: Despacha acciones de sistema Android, Linux, Shizuku, documentos y MCP,
//   delegando el subdominio de Nano Browser y PC7 a `agent_tool_browser_router.dart`.
// CÓMO FUNCIONA: Propaga el token de cancelación hasta los adaptadores físicos.
// POR QUÉ EXISTE: Mantiene el enrutador limpio, modular y bajo 199 líneas (SRP).

part of 'agent_tool_dispatcher.dart';

extension AgentToolExecutionRouter on AgentToolDispatcher {
  Future<String> _executeTool(
    ToolCall call, {
    ExecutionCancellationToken? cancellation,
  }) async {
    if (_dynamicRegistry != null && _dynamicRegistry.supportsTool(call.tool)) {
      return await _dynamicRegistry.dispatchCall(call);
    }
    if (call.tool.startsWith('nano.project.') ||
        call.tool.startsWith('nano.git.') ||
        call.tool == 'nano.repo.audit') {
      return _projectHandler.execute(call);
    }
    if (_agentMessagingAliases.contains(call.tool)) {
      return _executeMessagingTool(call, cancellation: cancellation);
    }
    final browserOut = await _tryExecuteBrowserTool(call);
    if (browserOut != null) return browserOut;

    switch (call.tool) {
      case 'screen':
        return (call.args?['readText'] == true || call.args?['mode'] == 'text')
            ? _uiHandler.readScreenText()
            : _uiHandler.describeScreen();
      case 'read_screen':
        return _uiHandler.readScreenText();
      case 'resolve':
        return (call.selectorArg?.isEmpty ?? true)
            ? '[tool] resolve requiere "selector".'
            : _uiHandler.resolve(call.selectorArg!);
      case 'tap':
        return (call.selectorArg?.isEmpty ?? true)
            ? '[tool] tap requiere "selector".'
            : _uiHandler.tap(call);
      case 'write':
        return (call.selectorArg?.isEmpty ?? true)
            ? '[tool] write requiere "selector".'
            : _uiHandler.write(call);
      case 'back':
        return _uiHandler.back(call);
      case 'home':
        return _uiHandler.navigate(call, 'Pantalla de inicio', 'home');
      case 'recents':
        return _uiHandler.navigate(call, 'Recientes', 'recents');
      case 'open_notifications':
        return _uiHandler.navigate(call, 'Sombra de notificaciones', 'notifications');
      case 'open_quick_settings':
        return _uiHandler.navigate(call, 'Ajustes rápidos', 'quick_settings');
      case 'swipe':
        return _uiHandler.doSwipe(call);
      case 'scroll':
        return _uiHandler.doScroll(call);
      case 'long_press':
        return _uiHandler.doLongPress(call);
      case 'open_system':
        return _uiHandler.openSystem(call);
      case 'launch_app':
        return _handleLaunchApp(call);
      case 'notifications':
        return _notificationHandler.listNotifications();
      case 'device_state':
        return _deviceHandler.deviceState();
      case 'shizuku_query_package':
        final pkgArg = (call.textArg ?? call.selectorArg ?? '').trim();
        return pkgArg.isEmpty
            ? '[tool] shizuku_query_package requiere <packageName>.'
            : _shizukuHandler.queryPackage(pkgArg);
      case 'force_stop_package':
        final pkgArg2 = (call.textArg ?? call.selectorArg ?? '').trim();
        return pkgArg2.isEmpty
            ? '[tool] force_stop_package requiere <packageName>.'
            : _shizukuHandler.forceStop(pkgArg2, platformStateReader: _platformStateReader);
      case 'install_package':
        final apkArg = (call.textArg ?? call.selectorArg ?? '').trim();
        return apkArg.isEmpty
            ? '[tool] install_package requiere <apkPath>.'
            : _shizukuHandler.install(apkArg);
      case 'grant_specific_permission':
        final pkgArg3 = (call.textArg ?? call.selectorArg ?? '').trim();
        final permArg = ((call.args?['permission'] as String?) ?? '').trim();
        if (pkgArg3.isEmpty || permArg.isEmpty) {
          return '[tool] grant_specific_permission requiere <packageName> y permission.';
        }
        return _shizukuHandler.grantPermission(pkgArg3, permArg);
      case 'reply_notification':
        return _handleReplyNotification(call);
      case 'dev.inspect_app' || 'inspect_app' || 'inspeccionar':
        return _appInspectorHandler.execute(call);
      case 'dev.diagnostics' || 'diagnostics' || 'diagnostico' || 'diagnóstico':
        return _diagnosticsHandler.execute(call);
      case 'dev.adb' || 'adb':
        return _adbHandler.execute(call);
      case 'dev.run_benchmark' || 'run_benchmark' || 'benchmark':
        return _benchmarkHandler.execute(call);
      case 'doc.analyze' ||
          'doc.summarize' ||
          'doc.draft' ||
          'doc.query' ||
          'doc.library_query' ||
          'doc.compare' ||
          'math.evaluate' ||
          'logic.evaluate':
        return _documentIntelligenceHandler.execute(call);
      case 'linux.list' ||
          'linux.readFile' ||
          'linux.readfile' ||
          'linux.file.read' ||
          'linux.writeFile' ||
          'linux.writefile' ||
          'linux.file.write' ||
          'linux.run' ||
          'linux.exec' ||
          'linux.script.run' ||
          'linux.agy' ||
          'agy' ||
          'agy.run':
        return _linuxHandler.executeLinuxTool(call, registry);
      case 'mcp.read' || 'mcp.device' || 'mcp.externalWrite' || 'mcp.privileged':
        return _mcpHandler.executeMcpTool(call);
      case 'catalog.search' ||
          'catalog.getPrice' ||
          'inventory.check' ||
          'calendar.available' ||
          'calendar.book' ||
          'memory.get' ||
          'memory.save':
        return BusinessMemoryToolHandler.execute(call);
      case 'personal.getStyle' ||
          'personal.findExamples' ||
          'conversation.classify' ||
          'conversation.composePersonal':
        final bridge = _formalToolBridge;
        return bridge == null ? '[tool] Puente formalToolRouter no configurado.' : bridge(call);
      default:
        if (call.tool.toLowerCase().startsWith('nano.linux.')) {
          return _semanticLinuxHandler.handleToolCall(call);
        }
        return '[tool] Herramienta desconocida "${call.tool}".';
    }
  }
}
