// nano_qa_ios_bridge_bar.dart — Barra de conexión iPhone USB (WDA) para Estudio QA en Escritorio.
//
// QUÉ HACE:
// Muestra en la versión de escritorio (Windows/macOS/Linux) el estado del iPhone conectado
// por USB y permite descubrirlo, iniciar/detener el túnel TCP `pymobiledevice3` (puerto 8100)
// y validar la salud HTTP de WebDriverAgent con un solo clic.
//
// CÓMO FUNCIONA:
// Encapsula su propia instancia de [NanoDesktopIosBridgeService] y libera el subproceso
// automáticamente en [dispose], notificando mensajes de estado al estudio padre.
//
// POR QUÉ EXISTE:
// Evita mezclar gestión de subprocesos iOS desktop dentro de `nano_qa_report_sheet.dart`
// respetando SRP y el límite `< 180` líneas.
library;

import 'package:flutter/material.dart';

import '../../engine/testing/nano_desktop_ios_bridge_service.dart';
import '../../engine/testing/nano_qa_driver_factory.dart';

/// Barra compacta de control iPhone USB visible únicamente en Escritorio.
class NanoQaIosBridgeBar extends StatefulWidget {
  const NanoQaIosBridgeBar({super.key, this.onStatusMessage});

  final ValueChanged<String>? onStatusMessage;

  @override
  State<NanoQaIosBridgeBar> createState() => _NanoQaIosBridgeBarState();
}

class _NanoQaIosBridgeBarState extends State<NanoQaIosBridgeBar> {
  final _bridge = NanoDesktopIosBridgeService();
  List<NanoIosUsbDevice> _devices = const [];
  bool _busy = false;
  bool _wdaReady = false;
  String _hint = 'Conecta un iPhone por USB y pulsa "Buscar".';

  @override
  void initState() {
    super.initState();
    if (NanoQaDriverFactory.isDesktopHost) _scanDevices();
  }

  @override
  void dispose() {
    _bridge.dispose();
    super.dispose();
  }

  Future<void> _scanDevices() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final res = await _bridge.listDevices();
      final health = await _bridge.checkWdaHealth();
      if (!mounted) return;
      setState(() {
        _devices = res.devices;
        _wdaReady = health.ok;
        if (!res.ok) {
          _hint = res.error;
        } else if (res.devices.isEmpty) {
          _hint = 'Sin iPhone USB detectado. Desbloquea y confía en este PC.';
        } else {
          final d = res.devices.first;
          _hint = '${d.name} (iOS ${d.iosVersion}) · ${health.ok ? "WDA listo" : "WDA inactivo"}';
        }
      });
      widget.onStatusMessage?.call(_hint);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleTunnel() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_bridge.isForwarding) {
        await _bridge.stopForward();
        if (!mounted) return;
        setState(() {
          _wdaReady = false;
          _hint = 'Túnel USB iOS detenido.';
        });
        widget.onStatusMessage?.call(_hint);
        return;
      }
      if (_devices.isEmpty) await _scanDevices();
      if (_devices.isEmpty) return;
      final target = _devices.first;
      final started = await _bridge.startForward(udid: target.udid);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final health = started ? await _bridge.checkWdaHealth() : null;
      if (!mounted) return;
      setState(() {
        _wdaReady = health?.ok == true;
        _hint = !started
            ? 'No se pudo iniciar el túnel USB hacia ${target.name}.'
            : _wdaReady
                ? 'Conectado a ${target.name} (WDA activo en 127.0.0.1:8100).'
                : 'Túnel abierto hacia ${target.name}, esperando WebDriverAgent en puerto 8100.';
      });
      widget.onStatusMessage?.call(_hint);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!NanoQaDriverFactory.isDesktopHost) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final pillColor = _wdaReady
        ? const Color(0xFF4ADE80)
        : (_bridge.isForwarding ? cs.primary : cs.outline);
    final pillLabel = _wdaReady
        ? 'WDA ACTIVO'
        : (_bridge.isForwarding ? 'TÚNEL 8100' : 'DESCONECTADO');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.phone_iphone_rounded, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Puente iOS USB (Escritorio)',
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: pillColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: pillColor.withValues(alpha: 0.45)),
                ),
                child: Text(
                  pillLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: pillColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(_hint, style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : _scanDevices,
                icon: const Icon(Icons.usb_rounded, size: 16),
                label: const Text('Buscar iPhone'),
              ),
              FilledButton.tonalIcon(
                onPressed: _busy ? null : _toggleTunnel,
                icon: Icon(_bridge.isForwarding ? Icons.link_off_rounded : Icons.link_rounded, size: 16),
                label: Text(_bridge.isForwarding ? 'Desconectar' : 'Conectar WDA'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
