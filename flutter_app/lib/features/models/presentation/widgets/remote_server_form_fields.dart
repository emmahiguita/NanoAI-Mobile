// remote_server_form_fields.dart — Campos de configuración y sonda para API Cloud / CLI / Servidor PC (< 199 líneas).
library;

import 'package:flutter/material.dart';
import '../../../../core/services/external_api_inference_adapter.dart';
import '../../../../core/services/llm_engine_client.dart';
import '../../../../core/services/remote_inference_config.dart';
import '../../../../core/theme/design_tokens.dart';

/// Ejecuta una prueba real de disponibilidad sobre Antigravity CLI, API Cloud o Servidor PC.
Future<(bool ok, String message)> probeRemoteInferenceTarget({
  required InferenceExecutionTarget target,
  required String url,
  required String apiKey,
  required String apiModel,
}) async {
  try {
    if (target == InferenceExecutionTarget.antigravityCli ||
        target == InferenceExecutionTarget.cloudApi) {
      final adapter = ExternalApiInferenceAdapter()
        ..updateConfig(RemoteInferenceConfig(
          target: target,
          serverUrl: url,
          apiKey: apiKey,
          apiModel: apiModel,
        ));
      final ready = await adapter.isReady();
      return (
        ready,
        ready
            ? (target == InferenceExecutionTarget.antigravityCli
                ? '¡Antigravity CLI (agy) detectado y listo en :nanoshell!'
                : '¡Configuración de API Cloud lista!')
            : 'Verifica la clave o disponibilidad del binario agy.',
      );
    }
    final testClient = LLMEngineClient(
      baseUrl: url,
      apiKey: apiKey.isEmpty ? null : apiKey,
    );
    try {
      final online = await testClient.isOnline(
        attempts: 2,
        requestTimeout: const Duration(seconds: 4),
      );
      return (
        online,
        online ? '¡Conectado a $url!' : 'No se pudo conectar a $url.',
      );
    } finally {
      testClient.dispose();
    }
  } catch (e) {
    return (false, 'Error: $e');
  }
}

class RemoteServerFormFields extends StatelessWidget {
  final InferenceExecutionTarget target;
  final TextEditingController urlCtrl;
  final TextEditingController keyCtrl;
  final TextEditingController modelCtrl;
  final bool obscureKey;
  final bool testing;
  final String? testResult;
  final bool? testSuccess;
  final VoidCallback onToggleObscure;
  final VoidCallback onTestConnection;

  const RemoteServerFormFields({
    super.key,
    required this.target,
    required this.urlCtrl,
    required this.keyCtrl,
    required this.modelCtrl,
    required this.obscureKey,
    required this.testing,
    required this.testResult,
    required this.testSuccess,
    required this.onToggleObscure,
    required this.onTestConnection,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = NanoThemeExtension.of(context).colors;
    final isCloud = target == InferenceExecutionTarget.cloudApi;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: urlCtrl,
          decoration: InputDecoration(
            labelText: isCloud
                ? 'Endpoint API (OpenAI / Gemini / DeepSeek / OpenRouter)'
                : 'URL del Servidor (PC / Red / VPN)',
            hintText: isCloud
                ? 'https://api.openai.com/v1'
                : 'http://192.168.1.100:8080',
            prefixIcon: const Icon(Icons.link_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          keyboardType: TextInputType.url,
        ),
        if (isCloud) ...[
          const SizedBox(height: 12),
          TextField(
            controller: modelCtrl,
            decoration: InputDecoration(
              labelText: 'Modelo de la API',
              hintText: 'gpt-4o-mini, deepseek-chat, gemini-2.5-flash',
              prefixIcon: const Icon(Icons.auto_awesome_rounded),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: keyCtrl,
          obscureText: obscureKey,
          decoration: InputDecoration(
            labelText: 'API Key (Almacenada en Keystore)',
            prefixIcon: const Icon(Icons.key_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            suffixIcon: IconButton(
              icon: Icon(obscureKey ? Icons.visibility : Icons.visibility_off),
              onPressed: onToggleObscure,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isCloud
              ? 'Compatible con cualquier endpoint /v1/chat/completions (OpenAI, DeepSeek, Groq, OpenRouter).'
              : 'Tip: Por cable USB usa `adb reverse tcp:8080 tcp:8080`. Por Wi-Fi usa la IP de tu PC.',
          style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: testing ? null : onTestConnection,
          icon: testing
              ? const SizedBox(
                  width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.network_check_rounded),
          label: Text(testing ? 'Comprobando…' : 'Probar Conexión / Motor'),
        ),
        if (testResult != null) ...[
          const SizedBox(height: 8),
          Text(
            testResult!,
            style: TextStyle(
              fontSize: 12.5, fontWeight: FontWeight.w600,
              color: testSuccess == true
                  ? Colors.greenAccent.shade700
                  : theme.colorScheme.error,
            ),
          ),
        ],
      ],
    );
  }
}
