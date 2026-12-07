// remote_server_form_fields.dart — Campos de configuración y sonda para API Cloud / CLI / Servidor PC (< 199 líneas).
library;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../../../core/services/remote_inference_config.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../automation/presentation/widgets/mcp/api_provider_settings_card.dart';

export 'remote_inference_probe.dart';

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
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
              : (!kIsWeb &&
                    (defaultTargetPlatform == TargetPlatform.windows ||
                        defaultTargetPlatform == TargetPlatform.linux ||
                        defaultTargetPlatform == TargetPlatform.macOS))
              ? 'Usa http://127.0.0.1:11434/v1 (Ollama), :1234/v1 (LM Studio) o :8080 (llama-server).'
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
                  ? colors.success
                  : colors.error,
            ),
          ),
        ],
        if (isCloud)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                final rootNav = Navigator.of(context, rootNavigator: true);
                final isWide = MediaQuery.sizeOf(context).width >= 820;
                Navigator.pop(context);
                if (isWide) {
                  showNanoGlassWindow<void>(
                    context: rootNav.context,
                    chrome: NanoWindowChrome.contentOwned,
                    constraints: const BoxConstraints(maxWidth: 1060, maxHeight: 740),
                    builder: (_) => const McpApiProviderSettingsCard(),
                  );
                } else {
                  rootNav.push<void>(
                    MaterialPageRoute(
                      builder: (_) => const McpApiProviderSettingsCard(),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.key_rounded, size: 16),
              label: const Text('Proveedores nativos (Claude, Gemini, Groq, OpenRouter)'),
            ),
          ),
      ],
    );
  }
}
