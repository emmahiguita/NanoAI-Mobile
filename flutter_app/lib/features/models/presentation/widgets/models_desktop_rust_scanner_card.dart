// models_desktop_rust_scanner_card.dart — Panel de escáner universal Rust y servidores PC (< 195 líneas).
//
// QUÉ HACE:
// Muestra en la columna izquierda del módulo Modelos en escritorio el estado real del
// escáner universal Rust (`nano_desktop_runtime.dll`), cuántos modelos locales se
// detectaron en el dispositivo y qué servidores IA locales escuchan en localhost.
//
// CÓMO FUNCIONA:
// Sondea endpoints locales al montarse mediante `DesktopModelStorageScanner.probeLocalEndpointsRust()`
// (FFI Rust en Isolate) y permite relanzar el escaneo universal o importar archivos GGUF.
//
// POR QUÉ EXISTE:
// Organiza el módulo de Modelos en escritorio de forma profesional sobre Rust real.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../../data/desktop_model_storage_scanner.dart';

part 'models_desktop_endpoint_chip.part.dart';
part 'models_desktop_rust_scanner_body.part.dart';

/// Tarjeta Liquid Glass de descubrimiento universal Rust y servidores locales en PC.
class ModelsDesktopRustScannerCard extends StatefulWidget {
  const ModelsDesktopRustScannerCard({
    super.key,
    required this.detectedCount,
    required this.totalInstalledGb,
    required this.isScanning,
    required this.onScanUniversal,
    required this.onImportFile,
  });

  final int detectedCount;
  final double totalInstalledGb;
  final bool isScanning;
  final VoidCallback onScanUniversal;
  final VoidCallback onImportFile;

  @override
  State<ModelsDesktopRustScannerCard> createState() =>
      _ModelsDesktopRustScannerCardState();
}

class _ModelsDesktopRustScannerCardState
    extends State<ModelsDesktopRustScannerCard> {
  List<DesktopLocalEndpointStatus> _endpoints = const [];
  bool _probing = false;
  String? _probeError;

  @override
  void initState() {
    super.initState();
    _probeEndpoints();
  }

  /// Actualiza el estado local de endpoints y deja visible si falló la llamada Rust.
  Future<void> _probeEndpoints() async {
    if (_probing) return;
    setState(() {
      _probing = true;
      _probeError = null;
    });
    try {
      final probed = await DesktopModelStorageScanner.probeLocalEndpointsRust();
      if (!mounted) return;
      setState(() {
        _endpoints = probed;
        _probing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _probeError = 'Sondeo Rust no disponible';
        _probing = false;
      });
    }
  }

  // QUÉ HACE: Presenta estado y acciones del escáner de PC dentro de una superficie de cristal.
  // CÓMO: Conserva los datos del sondeo Rust y separa escanear de importar archivos.
  // POR QUÉ: El panel lateral usa un solo filtro de fondo para mantener legibilidad y coste acotado.
  /// Delega el contenido visual al componente de estado del escáner.
  @override
  Widget build(BuildContext context) => _buildScannerBody(context);
}
