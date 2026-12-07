import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/voice/sherpa_tts_model_store.dart';
import 'omnivoice_preference.dart';
import 'omnivoice_server_dialog.dart';

/// Selector compacto de perfiles de voz clonada (OmniVoice `127.0.0.1:3900`).
class NanoAssistantVoiceSelector extends StatelessWidget {
  const NanoAssistantVoiceSelector({
    super.key,
    required this.preference,
    required this.busy,
  });

  final OmniVoicePreference preference;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    unawaited(SherpaTtsModelStore.instance.checkReady());
    return ListenableBuilder(
      listenable: Listenable.merge([preference, SherpaTtsModelStore.instance.state]),
      builder: (context, _) {
        final colors = Theme.of(context).colorScheme;
        final active = preference.selectedProfile;
        final label = preference.loading
            ? 'Cargando…'
            : active?.name ?? 'Sistema';
        final fg = busy
            ? colors.onSurfaceVariant.withValues(alpha: 0.45)
            : active != null
            ? colors.onSurface
            : colors.onSurfaceVariant;
        return PopupMenuButton<String>(
          enabled: !busy,
          tooltip: preference.error ?? 'Elegir voz clonada (OmniVoice)',
          onSelected: (value) {
            if (value == '__refresh__') {
              preference.refreshProfiles();
            } else if (value == '__server__') {
              showOmniVoiceServerDialog(context, preference);
            } else if (value == '__offline_tts__') {
              unawaited(SherpaTtsModelStore.instance.ensureDownloaded());
            } else if (value == '__system__') {
              preference.selectProfile(null);
            } else {
              preference.selectProfile(value);
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem<String>(
              value: '__system__',
              child: Text('Voz del sistema / Gemini Live'),
            ),
            _buildOfflineTtsItem(),
            if (preference.profiles.isNotEmpty) const PopupMenuDivider(),
            for (final p in preference.profiles)
              PopupMenuItem<String>(
                value: p.id,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      p.id == preference.selectedProfileId
                          ? Icons.check_circle_rounded
                          : Icons.graphic_eq_rounded,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text('${p.name} (${p.language})'),
                  ],
                ),
              ),
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              value: '__refresh__',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.refresh_rounded, size: 16),
                  const SizedBox(width: 8),
                  Text('Recargar (${preference.serverUrl})'),
                ],
              ),
            ),
            const PopupMenuItem<String>(
              value: '__server__',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lan_outlined, size: 16),
                  SizedBox(width: 8),
                  Text('Configurar IP (Wi-Fi / Tailscale)'),
                ],
              ),
            ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: colors.onSurface.withValues(
                alpha: active != null ? 0.13 : 0.06,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  active != null
                      ? Icons.record_voice_over_outlined
                      : Icons.tune_rounded,
                  size: 14,
                  color: fg,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: active != null
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  PopupMenuItem<String> _buildOfflineTtsItem() {
    final store = SherpaTtsModelStore.instance.state.value;
    final (icon, label) = switch (store.status) {
      SherpaTtsDownloadStatus.ready => (
        Icons.offline_pin_rounded,
        'Voz neural offline · Lista',
      ),
      SherpaTtsDownloadStatus.downloading => (
        Icons.downloading_rounded,
        'Descargando voz offline (${(store.progress * 100).round()}%)…',
      ),
      SherpaTtsDownloadStatus.extracting => (
        Icons.unarchive_outlined,
        'Extrayendo voz offline…',
      ),
      SherpaTtsDownloadStatus.error => (
        Icons.refresh_rounded,
        'Reintentar descarga voz offline (64 MB)',
      ),
      SherpaTtsDownloadStatus.idle => (
        Icons.download_for_offline_outlined,
        'Descargar voz neural offline (64 MB)',
      ),
    };
    return PopupMenuItem<String>(
      value: '__offline_tts__',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 8),
          Text(label),
        ],
      ),
    );
  }
}
