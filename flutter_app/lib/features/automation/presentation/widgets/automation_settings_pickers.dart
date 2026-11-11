import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/services/remote_inference_config.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import 'package:nanoai/features/automation/domain/automation_policy.dart';
import 'package:nanoai/features/automation/engine/messaging/tone_profile.dart';
import 'package:nanoai/features/automation/engine/messaging/tone_profile_providers.dart';
import 'package:nanoai/features/automation/engine/model/automation_model.dart';
import 'package:nanoai/features/models/application/models_provider.dart';
import 'package:nanoai/features/models/domain/local_model.dart';
import 'package:nanoai/features/models/presentation/widgets/remote_inference_dialog.dart';
import '../automation_visual_theme.dart';

part 'automation_settings_model_pickers.part.dart';

/// Funciones auxiliares y modales para la selección de parámetros del agente.
abstract class AutomationSettingsPickers {
  static String modelModeLabel(AutomationModelMode mode) => switch (mode) {
    AutomationModelMode.sameAsChat => 'Mismo que Chat (Local o API)',
    AutomationModelMode.specificModel => 'Modelo dedicado',
    AutomationModelMode.deterministicOnly => 'Solo determinista (IA apagada)',
  };

  static String modelModeDescription(
    AutomationModelMode mode,
  ) => switch (mode) {
    AutomationModelMode.sameAsChat =>
      'Usa el motor activo del Chat (Modelo Local, Antigravity CLI agy o API Cloud).',
    AutomationModelMode.specificModel =>
      'Usa un modelo local específico exclusivamente para Automatización.',
    AutomationModelMode.deterministicOnly =>
      'Desactiva el LLM/API (0 llamadas); ejecuta solo reglas y comandos exactos.',
  };

  static Future<void> pickMode(BuildContext context, WidgetRef ref) async {
    final selected = ref.read(settingsProvider).agentAutomationMode;
    final value = await showNanoGlassWindow<AgentAutomationMode>(
      context: context,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Modo de automatización',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                for (final mode in AgentAutomationMode.values)
                  ListTile(
                    leading: Icon(
                      mode == selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: mode == selected
                          ? AutomationVisual.of(context).accent
                          : AutomationVisual.of(context).textMuted,
                    ),
                    title: Text(mode.label),
                    subtitle: Text(mode.description),
                    onTap: () => Navigator.of(context).pop(mode),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (value != null) {
      ref.read(settingsProvider.notifier).setAgentAutomationMode(value);
    }
  }

  static Future<void> pickAutomationModelMode(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final selected = ref.read(settingsProvider).automationModelMode;
    final remoteCfg = ref.read(remoteInferenceConfigProvider);
    final value = await showNanoGlassWindow<AutomationModelMode>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Motor de razonamiento y API',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: Icon(
                    Icons.hub_rounded,
                    color: AutomationVisual.of(sheetCtx).accent,
                  ),
                  title: Text('Motor actual: ${remoteCfg.targetLabel}'),
                  subtitle: const Text(
                    'Toca aquí para alternar entre Modelo Local, Antigravity CLI (agy), API Cloud o Servidor PC.',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    if (context.mounted) {
                      await showRemoteInferenceSheet(context);
                    }
                  },
                ),
                const Divider(),
                for (final mode in AutomationModelMode.values)
                  ListTile(
                    leading: Icon(
                      mode == selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: mode == selected
                          ? AutomationVisual.of(sheetCtx).accent
                          : AutomationVisual.of(sheetCtx).textMuted,
                    ),
                    title: Text(modelModeLabel(mode)),
                    subtitle: Text(modelModeDescription(mode)),
                    onTap: () => Navigator.of(sheetCtx).pop(mode),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (value != null) {
      ref.read(settingsProvider.notifier).setAutomationModelMode(value);
      if (value == AutomationModelMode.specificModel && context.mounted) {
        await pickSpecificModel(context, ref);
      }
    }
  }

  static Future<void> pickSpecificModel(BuildContext context, WidgetRef ref) =>
      _pickSpecificModelImpl(context, ref);

  static Future<void> pickResponseTone(BuildContext context, WidgetRef ref) =>
      _pickResponseToneImpl(context, ref);
}
