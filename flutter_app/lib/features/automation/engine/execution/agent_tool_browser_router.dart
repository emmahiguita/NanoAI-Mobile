// agent_tool_browser_router.dart — Enrutador dedicado de herramientas de Nano Browser y PC7.
// QUÉ HACE: Despacha las herramientas gobernadas del navegador integrado (`browser.open`,
//   `browser.navigate`, `browser.read_page`, `browser.inspect_dom`, `browser.inspect_services`,
//   `browser.scroll`, `browser.nav`, `browser.fill_form`, `browser.click`, `pc7.query_docs`).
// CÓMO FUNCIONA: Resuelve argumentos tanto posicionales (`textArg`/`selectorArg`) como JSON
//   (`args['url']`, `args['library']`) para compatibilidad total con LLMs y clientes MCP.
// POR QUÉ EXISTE: Separa el dominio del navegador de `agent_tool_execution_router.dart` (< 199 líneas).

part of 'agent_tool_dispatcher.dart';

extension _AgentToolBrowserRouter on AgentToolDispatcher {
  /// Devuelve la salida si [call] pertenece al navegador, búsqueda web o Plugin PC7; `null` si no.
  Future<String?> _tryExecuteBrowserTool(ToolCall call) async {
    switch (call.tool) {
      case 'open_url' || 'browser.open' || 'browser.navigate':
        final urlArg = (call.textArg ??
                call.selectorArg ??
                (call.args?['url'] as String?) ??
                '')
            .trim();
        if (urlArg.isEmpty) return '[tool] ${call.tool} requiere "url".';
        return _webHandler.openUrl(
          urlArg,
          packageName: (call.args?['packageName'] as String?)?.trim(),
          agentProfile: (call.args?['agentProfile'] ?? call.args?['profile'])
              ?.toString()
              .trim(),
          newTab: call.tool == 'browser.open' || call.args?['newTab'] == true,
        );
      case 'fetch_web' || 'web_fetch' || 'http_get':
        final urlArg = (call.textArg ??
                call.selectorArg ??
                (call.args?['url'] as String?) ??
                '')
            .trim();
        if (urlArg.isEmpty) return '[tool] fetch_web requiere <url>.';
        return _webHandler.fetchWeb(urlArg);
      case 'browser.read_page' || 'browser.extract' || 'leer_web':
        return _browserDomHandler.readPage(call);
      case 'search_knowledge' || 'search_web' || 'browser.search':
        final q = (call.textArg ??
                call.selectorArg ??
                (call.args?['query'] as String?) ??
                '')
            .trim();
        if (q.isEmpty) return '[tool] search_knowledge requiere "query".';
        return _webHandler.searchKnowledge(q);
      case 'browser.inspect_dom' || 'inspect_dom' || 'dom':
        return _browserDomHandler.inspectDom();
      case 'browser.inspect_services' ||
          'browser_inspect_services' ||
          'devtools' ||
          'red_web':
        return _browserDomHandler.inspectServices();
      case 'browser.scroll':
        return _browserDomHandler.scrollPage(call);
      case 'browser.nav' ||
          'browser.back' ||
          'browser.forward' ||
          'browser.reload' ||
          'browser.select_tab' ||
          'browser.close_tab':
        return _browserDomHandler.navigateControl(call);
      case 'browser.wait_for' || 'wait_for':
        return _browserDomHandler.waitFor(call);
      case 'browser.fill_form' || 'fill_form':
        return _browserDomHandler.fillForm(call);
      case 'browser.click' || 'browser_click':
        return _browserDomHandler.clickElement(call);
      case 'browser.hover' || 'hover':
        return _browserDomHandler.hoverElement(call);
      case 'browser.press_key' || 'press_key':
        return _browserDomHandler.pressKey(call);
      case 'browser.extract_structured' || 'extract_web':
        return _browserDomHandler.extractStructured(call);
      case 'browser.eval_js' || 'eval_js':
        return _browserDomHandler.evalJs(call);
      case 'browser.run_flow' || 'run_flow':
        return _browserDomHandler.runFlow(call);
      case 'browser.download':
        return _browserDomHandler.downloadUrl(call);
      case 'browser.list_tabs' || 'tabs':
        return _browserDomHandler.listTabs();
      case 'pc7.query_docs' || 'pc7' || 'context7':
        return _browserDomHandler.queryPc7(call);
      case 'browser.audit_security' || 'audit_web' || 'seguridad_web':
        return _browserDomHandler.auditSecurity(call);
      case 'browser_ai_query' || 'reverse_agent_query':
        final provider = (call.args?['provider'] as String?)?.trim() ?? 'gemini';
        final prompt = (call.args?['prompt'] as String?) ??
            call.textArg ??
            call.selectorArg ??
            '';
        return _browserAgentHandler.executeQuery(
          provider: provider,
          prompt: prompt,
          headless: call.args?['headless'] != false,
        );
      case 'browser.ai.ask' ||
          'browser.ai.providers' ||
          'browser.ai.open' ||
          'browser.ai.get_response' ||
          'browser.ai.list':
        final adapter = _browserAiAdapter;
        if (adapter == null) return '[error] BrowserAiAdapter no está disponible.';
        return (await adapter.execute(call)).feedback;
      default:
        return null;
    }
  }

  /// Resuelve comandos `@...` de navegador, inspector DevTools, auditoría web y PC7.
  ToolCall? _tryResolveBrowserCommand(String verb, String rest) {
    final clean = rest.trim();
    switch (verb) {
      case 'dom' || 'inspect_dom':
        return const ToolCall(tool: 'browser.inspect_dom');
      case 'devtools' || 'red_web' || 'inspect_services':
        return const ToolCall(tool: 'browser.inspect_services');
      case 'audit_web' || 'seguridad_web':
        return ToolCall(tool: 'browser.audit_security', text: clean);
      case 'leer_web' || 'read_page':
        return ToolCall(tool: 'browser.read_page', text: clean);
      case 'pc7' || 'context7':
        final sep = rest.indexOf(' | ');
        return sep >= 0
            ? ToolCall(
                tool: 'pc7.query_docs',
                args: {'library': rest.substring(0, sep).trim(), 'query': rest.substring(sep + 3).trim()},
              )
            : ToolCall(tool: 'pc7.query_docs', args: {'library': clean, 'query': 'API overview and examples'});
      case 'fill' || 'fill_form':
        final sep = rest.indexOf(' | ');
        if (sep < 0) {
          return const ToolCall(
            tool: '_syntax_error',
            text: 'Sintaxis: @fill <selector> | <valor>. Ej: @fill input[name="q"] | Nano AI',
          );
        }
        return ToolCall(tool: 'browser.fill_form', selector: rest.substring(0, sep).trim(), text: rest.substring(sep + 3).trim());
      case 'click' || 'browser_click':
        if (clean.isEmpty) {
          return const ToolCall(tool: '_syntax_error', text: 'Sintaxis: @click <selector_o_texto>. Ej: @click Buscar');
        }
        return ToolCall(tool: 'browser.click', selector: clean);
      case 'hover':
        if (clean.isEmpty) {
          return const ToolCall(tool: '_syntax_error', text: 'Sintaxis: @hover <selector_o_id>. Ej: @hover @3');
        }
        return ToolCall(tool: 'browser.hover', selector: clean);
      case 'key' || 'press_key':
        if (clean.isEmpty) {
          return const ToolCall(tool: '_syntax_error', text: 'Sintaxis: @key <Enter|Escape|Tab|ArrowDown>.');
        }
        return ToolCall(tool: 'browser.press_key', text: clean);
      case 'extract_web' || 'extract_structured':
        return const ToolCall(tool: 'browser.extract_structured');
      case 'eval_js':
        if (clean.isEmpty) {
          return const ToolCall(tool: '_syntax_error', text: 'Sintaxis: @eval_js <expresion_js>.');
        }
        return ToolCall(tool: 'browser.eval_js', text: clean);
      case 'flow' || 'run_flow':
        if (clean.isEmpty) {
          return const ToolCall(tool: '_syntax_error', text: 'Sintaxis: @flow [{"action":"click","selector":"@1"}].');
        }
        return ToolCall(tool: 'browser.run_flow', text: clean);
      default:
        return null;
    }
  }
}
