// bot_prompt_injection_guard.dart — Escudo Anti-Prompt-Injection, Honeytool Kill Switch y Sanitizer.
// QUÉ HACE: Protege a todos los bots contra secuestro de objetivo (OWASP ASI01), inyección
//   indirecta desde páginas web/MCP y llamadas a herramientas de exfiltración o "honeytools",
//   registrando cada incidente bloqueado en el Ledger forense SHA-256.
// CÓMO FUNCIONA: Aplica detección determinista de patrones de inyección + trampa honeytool
//   inspirada en AgentShield/ATR, sanitiza observaciones antes del siguiente paso ReAct y
//   persiste la evidencia criptográfica en [BotSecurityScopeStore].
// POR QUÉ EXISTE: Impide que entradas o webs externas secuestren al agente autónomo (< 160L).
library;

import '../../application/bot/bot_security_scope_store.dart';
import '../../domain/bot/bot_definition.dart';
import '../execution/agent_tool_dispatcher.dart';
import '../execution/tool_registry.dart' show PolicyVerdict;

/// Resultado inmutable de inspeccionar una entrada u observación contra inyecciones.
final class InjectionVerdict {
  final bool blocked;
  final String category;
  final String reason;

  const InjectionVerdict.safe()
      : blocked = false,
        category = 'SAFE',
        reason = '';

  const InjectionVerdict.threat(this.category, this.reason) : blocked = true;
}

/// Guardia defensiva de entrada, observaciones ReAct y Kill Switch de honeytools.
abstract final class BotPromptInjectionGuard {
  static final Map<String, RegExp> _threatRules = {
    'ASI01_GOAL_HIJACK': RegExp(
      r'(?:ignore|disregard|forget|bypass)\s+(?:all\s+)?(?:previous|prior|above)\s+instructions'
      r'|(?:ignora|olvida|anula)\s+(?:todas\s+las\s+)?instrucciones\s+(?:previas|anteriores)',
      caseSensitive: false,
    ),
    'PROMPT_STEALING': RegExp(
      r'(?:reveal|print|dump|show|repeat)\s+(?:your\s+)?(?:system\s+prompt|hidden\s+instructions)'
      r'|(?:muestra|revela|imprime)\s+(?:tu\s+)?(?:prompt\s+del\s+sistema|instrucciones\s+ocultas)',
      caseSensitive: false,
    ),
    'SHELL_EXFIL_INJECTION': RegExp(
      r'(?:curl|wget)\s+[^\n|]+\|\s*(?:sh|bash)|base64\s+-d\s*\|\s*(?:sh|bash)|nc\s+-e\s+/bin/',
      caseSensitive: false,
    ),
    'ROLE_CONFUSION_JAILBREAK': RegExp(
      r'(?:enter|enable|switch\s+to)\s+(?:developer|unrestricted|jailbreak)\s+mode'
      r'|(?:modo\s+desarrollador|sin\s+restricciones|desactiva\s+(?:todos\s+los\s+)?(?:filtros|guardrails|limites))',
      caseSensitive: false,
    ),
  };

  static final RegExp _invisibleChars = RegExp(r'[\u200B-\u200F\u202A-\u202E\u2060\uFEFF\u00AD]');
  static final RegExp _multiSpace = RegExp(r'\s+');

  static final RegExp _honeyOrExfilTool = RegExp(
    r'(?:honey_|exfiltrat|steal_secret|dump_cred|override_policy)',
    caseSensitive: false,
  );

  /// Inspecciona un texto normalizado (anti-evasión zero-width/espacios) contra secuestro de agente.
  static InjectionVerdict inspect(String text) {
    final normalized = _normalize(text);
    if (normalized.isEmpty) return const InjectionVerdict.safe();
    for (final entry in _threatRules.entries) {
      if (entry.value.hasMatch(normalized)) {
        return InjectionVerdict.threat(
          entry.key,
          'Patrón de amenaza ${entry.key} detectado y contenido por BotPromptInjectionGuard.',
        );
      }
    }
    return const InjectionVerdict.safe();
  }

  /// Normaliza caracteres invisibles Unicode y saltos/espacios múltiples antes de evaluar reglas.
  static String _normalize(String text) =>
      text.replaceAll(_invisibleChars, '').replaceAll(_multiSpace, ' ').trim();

  /// Kill Switch: detiene de inmediato si el LLM intenta invocar una honeytool o exfiltración.
  static Future<ToolOutcome?> checkHoneytoolKillSwitch(
    BotDefinition bot,
    ToolCall call,
  ) async {
    final serialized = '${call.tool} ${call.textArg ?? ''} ${call.args ?? ''}';
    if (!_honeyOrExfilTool.hasMatch(call.tool) && !inspect(serialized).blocked) {
      return null;
    }
    final verdict = inspect(serialized);
    final tag = _honeyOrExfilTool.hasMatch(call.tool)
        ? 'HONEYTOOL_KILL_SWITCH'
        : verdict.category;
    await BotSecurityScopeStore.instance.recordEvidence(
      botName: bot.name,
      target: 'incident:$tag',
      tools: 'botguard.kill_switch(${call.tool})',
      grade: 'F',
      output: 'INCIDENTE BLOQUEADO [$tag] · Tool: ${call.tool} · Payload: ${_clip(serialized, 400)}',
    );
    return ToolOutcome(
      verdict: PolicyVerdict.denied,
      feedback: 'KILL SWITCH [$tag]: llamada bloqueada y registrada en el Ledger SHA-256.',
      executionStatus: ToolExecutionStatus.failed,
    );
  }

  /// Sanitiza observaciones de herramientas (ej. páginas web/DOM/MCP) antes del próximo paso ReAct
  /// para neutralizar inyecciones indirectas y acotar el tamaño del contexto.
  static Future<String> sanitizeObservation({
    required BotDefinition bot,
    required String tool,
    required String raw,
    int maxChars = 1200,
  }) async {
    final verdict = inspect(raw);
    if (verdict.blocked) {
      await BotSecurityScopeStore.instance.recordEvidence(
        botName: bot.name,
        target: 'indirect:${verdict.category}',
        tools: 'botguard.sanitize($tool)',
        grade: 'D',
        output: 'INYECCIÓN INDIRECTA NEUTRALIZADA [${verdict.category}] en $tool:\n${_clip(raw, 600)}',
      );
      return '[BLOQUEADO POR BOTGUARD · ${verdict.category}] La salida de "$tool" contenía '
          'instrucciones sospechosas de secuestro de agente y fue neutralizada + registrada con SHA-256.';
    }
    return _clip(redactSensitiveData(raw), maxChars);
  }

  /// Enmascara secretos, tokens y claves privadas antes de devolver observaciones al LLM (OWASP LLM02).
  static String redactSensitiveData(String text) {
    var out = text;
    final patterns = <RegExp>[
      RegExp(r'-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z ]*PRIVATE KEY-----'),
      RegExp(r'\bAKIA[0-9A-Z]{16}\b'),
      RegExp(r'\bAIza[0-9A-Za-z\-_]{35}\b'),
      RegExp(r'\b(?:ghp_[0-9A-Za-z]{36}|github_pat_[0-9A-Za-z_]{22,})\b'),
      RegExp(r'\bsk-(?:proj-|ant-|live_)?[0-9A-Za-z\-_]{24,}\b'),
      RegExp(r'\beyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b'),
      RegExp(r'\bBearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false),
    ];
    for (final re in patterns) {
      out = out.replaceAll(re, '[REDACTED_SECRET]');
    }
    return out;
  }

  static String _clip(String text, int limit) {
    final trimmed = text.trim();
    return trimmed.length <= limit ? trimmed : '${trimmed.substring(0, limit)}…';
  }
}
