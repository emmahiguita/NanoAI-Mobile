import 'dart:convert';

import '../../../services/cactus_inference_adapter.dart';
import '../../../services/llm_engine_client.dart';
import '../domain/nano_domain_tool_schemas.dart';
import '../domain/nano_intent_domain.dart';
import '../domain/nano_needle_result.dart';

/// QUÉ HACE:
/// Ejecuta inferencia real de tool-calling sobre Cactus Needle 3 nativo
/// o sobre el `LLMEngineClient` activo restringida al dominio acotado.
///
/// CÓMO FUNCIONA:
/// 1. Prioriza el binario nativo Cactus con Needle 3 (sub-50ms, 300+ tok/s).
/// 2. Si no está instalado, respalda sobre el motor LLM activo (LiteRT/MNN/GGUF).
class NanoNeedleLlmExtractor {
  final CactusInferenceAdapter? cactus;

  const NanoNeedleLlmExtractor({this.cactus});

  Future<NanoNeedleResult?> extract({
    required String prompt,
    required NanoIntentDomain domain,
    required LLMEngineClient? engine,
  }) async {
    // 1. Intenta inferencia ultra-rápida con Cactus Needle 3 nativo si está listo
    final cactusAdapter = cactus ?? CactusInferenceAdapter.instance;
    try {
      if (await cactusAdapter.isReady()) {
        final tools = NanoDomainToolSchemas.schemasFor(domain);
        if (tools.isNotEmpty) {
          final nativeResult = await cactusAdapter.extractTools(
            prompt: prompt,
            tools: tools,
          );
          if (nativeResult != null) return nativeResult;
        }
      }
    } catch (_) {}

    // 2. Respaldo sobre el motor LLM activo en memoria
    final allowedTools = domain.toolIdentifiers;
    if (engine == null || allowedTools.isEmpty) return null;

    final stopwatch = Stopwatch()..start();
    try {
      final ready = await engine
          .hasModel()
          .timeout(const Duration(seconds: 2), onTimeout: () => false);
      if (!ready) return null;

      final result = await engine.generate(
        prompt: _buildPrompt(prompt, domain, allowedTools),
        temperature: 0.05,
        maxTokens: 220,
        requestTimeout: const Duration(seconds: 12),
      );
      return _parseResult(
        rawText: result.text,
        allowedTools: allowedTools.toSet(),
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    } catch (_) {
      return null;
    }
  }

  String _buildPrompt(
    String userPrompt,
    NanoIntentDomain domain,
    List<String> tools,
  ) {
    return '''
Eres el enrutador de herramientas Needle para el dominio "${domain.name}".
Herramientas permitidas (usa SOLO estos nombres exactos):
${tools.map((t) => '- $t').join('\n')}

Reglas:
- Responde ÚNICAMENTE con un objeto JSON válido, sin texto adicional ni markdown.
- Formato exacto: {"calls":[{"name":"<tool>","arguments":{...}}],"confidence":0.0}
- Para mensajería (*.send_message, *.open_chat, *.share_file) usa {"contact":"<contacto>","text":"<mensaje>","autoSend":true}.
- Para navegador: open_url/fetch_web usan {"url":"<https://...>"}; search_knowledge usa {"query":"<consulta>"}.
- Para Android: tap/write usan {"selector":"<texto_o_id>"}; launch_app usa {"package":"<paquete_o_app>"}; back/home/screen usan {}.
- Para terminal: linux.run usa {"command":"<cmd>"}; linux.readFile/writeFile usan {"path":"<ruta>"}.
- Para sistema: device.set_alarm usa {"hour":8,"minutes":0,"message":"<etiqueta>"}; device_state/dev.diagnostics usan {}.
- Si la petición es solo conversacional y no requiere herramientas, devuelve {"calls":[],"confidence":0.9}.

Usuario: $userPrompt
JSON:''';
  }

  NanoNeedleResult? _parseResult({
    required String rawText,
    required Set<String> allowedTools,
    required int latencyMs,
  }) {
    final jsonText = _extractJsonObject(rawText);
    if (jsonText == null) return null;

    final decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, dynamic>) return null;

    final rawCalls = decoded['calls'];
    if (rawCalls is! List) return null;

    final validatedCalls = <Map<String, dynamic>>[];
    for (final item in rawCalls) {
      if (item is! Map) continue;
      final name = item['name']?.toString().trim() ?? '';
      if (!allowedTools.contains(name)) continue;
      final rawArgs = item['arguments'];
      final args = rawArgs is Map
          ? Map<String, dynamic>.from(rawArgs)
          : <String, dynamic>{};
      validatedCalls.add({'name': name, 'arguments': args});
    }

    final rawConfidence = decoded['confidence'];
    final confidence = rawConfidence is num
        ? rawConfidence.toDouble().clamp(0.0, 1.0)
        : (validatedCalls.isEmpty ? 0.85 : 0.9);

    return NanoNeedleResult(
      functionCalls: validatedCalls,
      confidence: confidence,
      latencyMs: latencyMs,
      isOffline: true,
      rawOutput: rawText,
    );
  }

  String? _extractJsonObject(String raw) {
    final start = raw.indexOf('{');
    if (start == -1) return null;
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (var i = start; i < raw.length; i++) {
      final ch = raw[i];
      if (escaped) {
        escaped = false;
        continue;
      }
      if (ch == '\\' && inString) {
        escaped = true;
        continue;
      }
      if (ch == '"') {
        inString = !inString;
        continue;
      }
      if (inString) continue;
      if (ch == '{') depth++;
      if (ch == '}') {
        depth--;
        if (depth == 0) return raw.substring(start, i + 1);
      }
    }
    return null;
  }
}
