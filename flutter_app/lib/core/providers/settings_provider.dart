// settings_provider.dart — Gestor reactivo de configuración global de Nano AI.
//
// QUÉ HACE:
// Centraliza el estado reactivo, la deserialización de temas y los mutadores
// de preferencias con persistencia automática en disco.
//
// CÓMO FUNCIONA:
// - Notifica a la UI mediante [StateNotifier] y providers derivados de Riverpod.
// - Implementa conflación de escrituras para evitar saturación de I/O en sliders continuos.
// - Sincroniza reactivamente el [ThemeMode] del sistema con [NanoThemeCatalog].
//
// POR QUÉ:
// Aplica principios SOLID y arquitectura modular dividiendo el código en partes
// ([settings_repository.part.dart], [settings_state.part.dart]) estrictamente < 200 líneas.
library settings_provider;

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/services/voice/live_audio_channel.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nanoai/features/automation/domain/automation_policy.dart';
import 'package:nanoai/features/automation/engine/model/automation_model.dart';

part 'settings_repository.part.dart';
part 'settings_state.part.dart';

/// Notificador de estado de configuración con persistencia atómica y fail-safe rollback.
class SettingsNotifier extends StateNotifier<SettingsState> {
  final SettingsRepository _repo;
  final Future<void> Function()? _stopVoiceOutput;

  SettingsState _durableState = const SettingsState();
  int _mutationRevision = 0;
  int _durableRevision = 0;

  SettingsNotifier(this._repo, {Future<void> Function()? stopVoiceOutput})
    : _stopVoiceOutput = stopVoiceOutput,
      super(const SettingsState());

  /// Inicializa el estado cargando de disco las preferencias duraderas.
  Future<void> init() async {
    await _repo.init();
    final loaded = await _repo.load();
    _durableState = loaded;
    _mutationRevision = 0;
    _durableRevision = 0;
    LiveAudioChannel.audioOutputMuted.value = !loaded.voiceEnabled;
    state = loaded;
  }

  Future<void> _lastWrite = Future<void>.value();

  /// Persiste asíncronamente con conflación de escrituras.
  Future<void> _persist(SettingsState s) {
    final rev = ++_mutationRevision;
    state = s;
    final write = _lastWrite.then((_) async {
      if (rev != _mutationRevision) return;
      try {
        await _repo.save(s);
        if (rev >= _durableRevision) {
          _durableRevision = rev;
          _durableState = s;
        }
      } catch (e) {
        debugPrint('[settings] fallo al persistir (rev=$rev): $e — rollback');
        if (rev == _mutationRevision) {
          state = _durableState;
        }
        rethrow;
      }
    });
    _lastWrite = write.catchError((Object _) {});
    return write;
  }

  /// QUÉ HACE: Cambia el tema visual universal normalizando alias heredados.
  void setThemeMode(String m) =>
      _persist(state.copyWith(themeMode: NanoThemeCatalog.normalize(m)));

  /// Modificadores de muestreo de inferencia LLM.
  void setTemperature(double v) => _persist(state.copyWith(temperature: v));
  void setTopP(double v) => _persist(state.copyWith(topP: v));
  void setMaxTokens(int v) => _persist(state.copyWith(maxTokens: v));

  /// Escritorio móvil y terminal VNC.
  void setVncPassword(String v) => _persist(state.copyWith(vncPassword: v));
  void setDesktopMobileMode(bool v) =>
      _persist(state.copyWith(desktopMobileMode: v));

  /// Configuración de agentes y modelos locales.
  void setAgentAutomationMode(AgentAutomationMode v) =>
      _persist(state.copyWith(agentAutomationMode: v));
  void setAutomationModelMode(AutomationModelMode v) =>
      _persist(state.copyWith(automationModelMode: v));
  void setAutomationModel(String id, String path) => _persist(
    state.copyWith(automationModelId: id, automationModelPath: path),
  );
  void setChatModel(String id, String path) =>
      _persist(state.copyWith(chatModelId: id, chatModelPath: path));

  /// Configuración de personalización y respuesta inteligente en WhatsApp.
  void setWaStyleEnabled(bool v) => _persist(state.copyWith(waStyleEnabled: v));
  void setWaStyleText(String v) => _persist(state.copyWith(waStyleText: v));
  void setWaReplyDelaySeconds(int v) =>
      _persist(state.copyWith(waReplyDelaySeconds: v.clamp(0, 60)));
  void setWaAutonomyMode(String v) =>
      _persist(state.copyWith(waAutonomyMode: v));
  void setWaTargetContactsMode(String v) =>
      _persist(state.copyWith(waTargetContactsMode: v));

  /// Activa o desactiva la salida de audio global cortando en <20ms cualquier voz activa.
  Future<void> setVoiceEnabled(bool v) async {
    LiveAudioChannel.audioOutputMuted.value = !v;
    if (!v) {
      try {
        await _stopVoiceOutput?.call();
      } catch (_) {}
    }
    if (state.voiceEnabled == v) return;
    await _persist(state.copyWith(voiceEnabled: v));
  }

  /// Alterna con un toque el audio hablado (activo <-> silenciado).
  Future<void> toggleVoiceEnabled() => setVoiceEnabled(!state.voiceEnabled);

  /// Parámetros ópticos de GlassSurface (vidrio líquido hiperrealista).
  void setGlassEnabled(bool v) => _persist(state.copyWith(glassEnabled: v));
  void setGlassOpacity(double v) =>
      _persist(state.copyWith(glassOpacity: v.clamp(0.05, 1.0)));
  void setGlassClarity(double v) =>
      _persist(state.copyWith(glassClarity: v.clamp(0.0, 1.0)));
  void setGlassBlur(double v) =>
      _persist(state.copyWith(glassBlur: v.clamp(0.0, 40.0)));

  /// Activa o desactiva el Modo Desarrollador de forma persistente.
  void setDeveloperMode(bool v) => _persist(state.copyWith(developerMode: v));
}

/// Proveedor global reactivo de [SettingsNotifier].
final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>(
  (ref) => SettingsNotifier(
    ref.read(settingsRepoProvider),
    stopVoiceOutput: () async {
      await NanoRuntimeApi.instance.stopVoicePlayback();
      await LiveAudioChannel().flushOutput();
    },
  ),
);

/// Proveedor derivado sincronizado con el catálogo universal de temas.
/// Selecciona únicamente [SettingsState.themeMode] para no recomputar en ajustes de IA.
final themeModeProvider = Provider<ThemeMode>((ref) {
  final m = ref.watch(settingsProvider.select((s) => s.themeMode));
  return NanoThemeCatalog.themeModeFor(m);
});

/// Deserializa AutomationModelMode por nombre de forma segura.
AutomationModelMode _modeFromName(String? name) {
  for (final m in AutomationModelMode.values) {
    if (m.name == name) return m;
  }
  return AutomationModelMode.sameAsChat;
}
