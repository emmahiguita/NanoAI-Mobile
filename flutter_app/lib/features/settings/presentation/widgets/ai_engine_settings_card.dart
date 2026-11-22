import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/providers/app_providers.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';
import 'settings_slider_tile.dart';

/// Parámetros del motor de inferencia IA (Temperatura, Top-P, Longitud máxima) y voz.
class AiEngineSettingsCard extends StatelessWidget {
  final SettingsState state;
  final SettingsNotifier notifier;
  final NanoColors colors;

  const AiEngineSettingsCard({
    super.key,
    required this.state,
    required this.notifier,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AutomationSectionLabel('Generación de IA'),
        SettingsSliderTile(
          label: 'Creatividad (Temperature)',
          value: state.temperature,
          min: 0.1,
          max: 1.5,
          divisions: 14,
          fractionDigits: 2,
          onChanged: notifier.setTemperature,
          colors: colors,
        ),
        SettingsSliderTile(
          label: 'Diversidad (Top-P)',
          value: state.topP,
          min: 0.1,
          max: 1.0,
          divisions: 9,
          fractionDigits: 2,
          onChanged: notifier.setTopP,
          colors: colors,
        ),
        SettingsSliderTile(
          label: 'Límite de tokens',
          value: state.maxTokens.toDouble(),
          min: 64,
          max: 4096,
          divisions: 63,
          fractionDigits: 0,
          unit: 'tk',
          onChanged: (v) => notifier.setMaxTokens(v.round()),
          colors: colors,
        ),
        const Divider(height: 1),
        const SizedBox(height: 8),
        const AutomationSectionLabel('Voz y Audio'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              Icon(
                state.voiceEnabled
                    ? CupertinoIcons.speaker_2
                    : CupertinoIcons.speaker_slash,
                size: 20,
                color: state.voiceEnabled
                    ? colors.primary
                    : colors.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Respuestas de voz',
                      style: textTheme.titleSmall?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.voiceEnabled
                          ? 'Locución automática de síntesis de voz activa.'
                          : 'Solo texto en pantalla.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: state.voiceEnabled,
                onChanged: notifier.setVoiceEnabled,
                activeThumbColor: colors.primary,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
