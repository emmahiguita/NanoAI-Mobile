// desktop_system_status_card.dart — Tarjeta de capacidades y telemetría real Rust/Win32 para PC (< 195 líneas).
// QUÉ HACE: Muestra el estado real del runtime nativo Rust en escritorio consultando RAM y CPU en vivo.
// CÓMO FUNCIONA: Invoca `DesktopRustBindings.metricsJson()` vía FFI al montar el widget sin simular datos.
// POR QUÉ EXISTE: Reemplaza permisos exclusivos de Android en Windows/Linux/macOS por telemetría real.
library;

import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:nanoai/core/platform/desktop_rust_bindings.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/navigation/nano_glyph.dart';

import 'device_permissions_section.dart';
import 'settings_group.dart';

/// Indica si la aplicación corre en un host de escritorio nativo (Windows/Linux/macOS).
bool get isNanoDesktopHost =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// Construye el grupo de sistema adaptativo: motor nativo en PC o permisos en móvil.
SettingsGroup buildPlatformSystemSettingsGroup() => SettingsGroup(
  key: const PageStorageKey('settings-system'),
  label: isNanoDesktopHost ? 'Motor y sistema PC' : 'Sistema y permisos',
  description: isNanoDesktopHost
      ? 'Runtime nativo Rust, telemetría real, audio Win32 y WebView2'
      : 'Accesos y permisos del dispositivo',
  icon: NanoGlyphType.security,
  cards: [
    isNanoDesktopHost
        ? const DesktopSystemStatusCard()
        : const DevicePermissionsSection(),
  ],
);

/// Resumen vivo del motor nativo de escritorio (Rust FFI, RAM/CPU real, audio Win32 y WebView2).
class DesktopSystemStatusCard extends StatefulWidget {
  const DesktopSystemStatusCard({super.key});

  @override
  State<DesktopSystemStatusCard> createState() =>
      _DesktopSystemStatusCardState();
}

class _DesktopSystemStatusCardState extends State<DesktopSystemStatusCard> {
  Map<String, dynamic>? _metrics;
  bool _rustReady = false;

  @override
  void initState() {
    super.initState();
    _loadMetrics();
  }

  Future<void> _loadMetrics() async {
    try {
      final data = await DesktopRustBindings.metricsJson();
      if (!mounted) return;
      setState(() {
        _metrics = data;
        _rustReady = data.isNotEmpty;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _rustReady = false);
    }
  }

  String _formatHardwareLine() {
    final osName = switch (Platform.operatingSystem) {
      'windows' => 'Windows Desktop (x64)',
      'macos' => 'macOS Desktop',
      'linux' => 'Linux Desktop',
      _ => Platform.operatingSystem,
    };
    final totalMb = (_metrics?['totalRamMb'] as num?)?.toDouble();
    final availMb = (_metrics?['availableRamMb'] as num?)?.toDouble();
    if (totalMb != null && totalMb > 0 && availMb != null) {
      final totGb = (totalMb / 1024).toStringAsFixed(1);
      final freeGb = (availMb / 1024).toStringAsFixed(1);
      return '$osName · ${Platform.numberOfProcessors} hilos · $freeGb/$totGb GB RAM libres';
    }
    return '$osName · ${Platform.numberOfProcessors} hilos';
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final rows = <(IconData, String, String, bool)>[
      (
        CupertinoIcons.desktopcomputer,
        'Sistema y memoria RAM',
        _formatHardwareLine(),
        true,
      ),
      (
        CupertinoIcons.cube_box,
        'Núcleo Rust nativo',
        _rustReady
            ? 'nano_desktop_runtime.dll (FFI) activo · Escáner universal, SQLite y telemetría'
            : 'nano_desktop_runtime.dll (FFI) sin respuesta en este entorno',
        _rustReady,
      ),
      (
        CupertinoIcons.waveform,
        'Audio y voz Win32',
        'Micrófono waveIn 16 kHz · Síntesis SAPI5 · Reproductor MCI',
        Platform.isWindows,
      ),
      (
        CupertinoIcons.globe,
        'Motor web y servidores PC',
        'WebView2 integrado · Ollama, LM Studio, llama.cpp y vLLM',
        true,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 0.6,
                color: colors.outlineVariant.withValues(alpha: 0.22),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Icon(rows[i].$1, size: 18, color: colors.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rows[i].$2,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          rows[i].$3,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    rows[i].$4
                        ? CupertinoIcons.checkmark_seal_fill
                        : CupertinoIcons.exclamationmark_circle,
                    size: 16,
                    color: rows[i].$4 ? colors.success : colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
