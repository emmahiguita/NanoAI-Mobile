/// QUÉ HACE: Presets rápidos de conexión remota para Desktop PC (Ollama, LM Studio, Cloud API).
/// CÓMO FUNCIONA: Rellena endpoint y modelo sugerido manteniendo editable la API Key del usuario.
/// POR QUÉ: Evita memorizar puertos y URLs al conectar modelos locales o cloud desde PC (< 100 líneas).
library;

import 'package:flutter/material.dart';

import '../../../../core/services/remote_inference_config.dart';
import '../../../../core/theme/design_tokens.dart';

typedef RemoteEndpointPreset = ({
  String label,
  String url,
  String model,
  IconData icon,
});

/// Chips de presets reales adaptados al destino elegido (Servidor PC o API Cloud).
class RemoteInferencePresetChips extends StatelessWidget {
  const RemoteInferencePresetChips({
    super.key,
    required this.target,
    required this.currentUrl,
    required this.onSelectPreset,
  });

  final InferenceExecutionTarget target;
  final String currentUrl;
  final ValueChanged<RemoteEndpointPreset> onSelectPreset;

  static const _pcPresets = <RemoteEndpointPreset>[
    (
      label: 'llama-server (:8080)',
      url: 'http://127.0.0.1:8080',
      model: '',
      icon: Icons.bolt_rounded,
    ),
    (
      label: 'Ollama (:11434)',
      url: 'http://127.0.0.1:11434/v1',
      model: '',
      icon: Icons.dns_rounded,
    ),
    (
      label: 'LM Studio (:1234)',
      url: 'http://127.0.0.1:1234/v1',
      model: '',
      icon: Icons.computer_rounded,
    ),
  ];

  static const _cloudPresets = <RemoteEndpointPreset>[
    (
      label: 'OpenAI',
      url: 'https://api.openai.com/v1',
      model: 'gpt-4o-mini',
      icon: Icons.auto_awesome_rounded,
    ),
    (
      label: 'DeepSeek',
      url: 'https://api.deepseek.com',
      model: 'deepseek-chat',
      icon: Icons.psychology_rounded,
    ),
    (
      label: 'Gemini',
      url: 'https://generativelanguage.googleapis.com/v1beta/openai',
      model: 'gemini-2.5-flash',
      icon: Icons.stars_rounded,
    ),
    (
      label: 'Groq',
      url: 'https://api.groq.com/openai/v1',
      model: 'openai/gpt-oss-20b',
      icon: Icons.flash_on_rounded,
    ),
    (
      label: 'OpenRouter',
      url: 'https://openrouter.ai/api/v1',
      model: 'openai/gpt-4o-mini',
      icon: Icons.hub_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final presets = target == InferenceExecutionTarget.remotePc
        ? _pcPresets
        : _cloudPresets;
    final colors = NanoThemeExtension.of(context).colors;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in presets)
          ActionChip(
            avatar: Icon(p.icon, size: 15, color: colors.accent),
            label: Text(p.label, style: const TextStyle(fontSize: 12)),
            side: BorderSide(
              color: currentUrl.trim() == p.url
                  ? colors.accent
                  : colors.outlineVariant.withValues(alpha: 0.35),
            ),
            backgroundColor: currentUrl.trim() == p.url
                ? colors.accent.withValues(alpha: 0.14)
                : colors.surfaceVariant.withValues(alpha: 0.35),
            onPressed: () => onSelectPreset(p),
          ),
      ],
    );
  }
}

/// Cabecera informativa del modo seleccionado en la columna derecha de escritorio.
class RemoteInferenceTargetBanner extends StatelessWidget {
  const RemoteInferenceTargetBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: colors.accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
