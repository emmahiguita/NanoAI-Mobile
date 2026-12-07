// semantic_mcp_policies.dart — Políticas semánticas para MCP, Browser DOM/DevTools y PC7.
// QUÉ HACE: Define el riesgo canónico, confirmación y política de replay de cada herramienta
//   del navegador integrado, conectores MCP y diagnóstico de sistema.
// CÓMO FUNCIONA: Alimenta `kAutomationSemanticPolicies` para que herramientas de solo lectura
//   (`browser.list_tabs`, `browser.wait_for`, `browser.read_page`, `browser.inspect_services`,
//   `pc7.query_docs`) nunca caigan por error en `irreversibleCommit`.
// POR QUÉ EXISTE: Garantiza automatización web fluida y segura bajo PolicyEngine (< 199 líneas).

part of 'semantic_policy.dart';

/// Contratos MCP, Browser DOM, DevTools, PC7 y CLI agy: el transporte no define consentimiento.
const _semanticMcpPolicies = <String, SemanticActionDefinition>{
  'mcp.read': SemanticActionDefinition(
    requiredInputs: ['mcpTool'],
    risk: SemanticActionRisk.observation,
  ),
  'mcp.device': SemanticActionDefinition(
    requiredInputs: ['mcpTool'],
    risk: SemanticActionRisk.navigation,
    requiresConfirmation: true,
  ),
  'mcp.externalWrite': SemanticActionDefinition(
    requiredInputs: ['mcpTool'],
    risk: SemanticActionRisk.irreversibleCommit,
    irreversible: true,
    requiresConfirmation: true,
  ),
  'mcp.privileged': SemanticActionDefinition(
    requiredInputs: ['mcpTool'],
    risk: SemanticActionRisk.irreversibleCommit,
    irreversible: true,
    requiresConfirmation: true,
  ),
  'dev.inspect_app': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'dev.diagnostics': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'dev.run_benchmark': SemanticActionDefinition(
    risk: SemanticActionRisk.navigation,
    requiresConfirmation: true,
  ),
  'dev.adb': SemanticActionDefinition(
    risk: SemanticActionRisk.irreversibleCommit,
    irreversible: true,
    requiresConfirmation: true,
  ),
  'search_knowledge': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.inspect_dom': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.wait_for': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.list_tabs': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.read_page': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.inspect_services': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.scroll': SemanticActionDefinition(
    risk: SemanticActionRisk.navigation,
  ),
  'browser.nav': SemanticActionDefinition(
    risk: SemanticActionRisk.navigation,
  ),
  'pc7.query_docs': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.audit_security': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.extract_structured': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.hover': SemanticActionDefinition(
    risk: SemanticActionRisk.navigation,
  ),
  'browser.press_key': SemanticActionDefinition(
    risk: SemanticActionRisk.reversibleWrite,
    requiresConfirmation: true,
  ),
  'browser.eval_js': SemanticActionDefinition(
    risk: SemanticActionRisk.reversibleWrite,
    requiresConfirmation: true,
  ),
  'browser.run_flow': SemanticActionDefinition(
    risk: SemanticActionRisk.reversibleWrite,
    requiresConfirmation: true,
  ),
  'browser.fill_form': SemanticActionDefinition(
    risk: SemanticActionRisk.reversibleWrite,
    replayPolicy: SemanticReplayPolicy.safeReplace,
    requiresConfirmation: true,
  ),
  'browser.click': SemanticActionDefinition(
    risk: SemanticActionRisk.reversibleWrite,
    requiresConfirmation: true,
  ),
  'browser.download': SemanticActionDefinition(
    risk: SemanticActionRisk.reversibleWrite,
    requiresConfirmation: true,
  ),
  'linux.agy': SemanticActionDefinition(
    risk: SemanticActionRisk.reversibleWrite,
    requiresConfirmation: true,
  ),
  'browser_ai_query': SemanticActionDefinition(
    risk: SemanticActionRisk.irreversibleCommit,
    irreversible: true,
    requiresConfirmation: true,
  ),
  'browser.ai.ask': SemanticActionDefinition(
    risk: SemanticActionRisk.irreversibleCommit,
    irreversible: true,
    requiresConfirmation: true,
  ),
  'browser.ai.providers': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.ai.get_response': SemanticActionDefinition(
    risk: SemanticActionRisk.observation,
  ),
  'browser.ai.open': SemanticActionDefinition(
    risk: SemanticActionRisk.navigation,
  ),
  'device.set_alarm': SemanticActionDefinition(
    risk: SemanticActionRisk.reversibleWrite,
    requiresConfirmation: true,
  ),
};
