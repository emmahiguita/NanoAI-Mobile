// nano_siata_floating_window.dart — Ventana PiP flotante arrastrable del mapa interactivo.
// QUÉ HACE: Permite mantener el mapa abierto en modo píldora o ventana flotante sobre el Chat.
// CÓMO FUNCIONA: Usa Overlay raíz, respeta tokens del tema y permite volver al modal completo.
// POR QUÉ: Conecta el modo PiP con el visor modal y tarjetas del Chat (< 199 líneas).
import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';

import '../../domain/nano_map_target.dart';
import 'nano_siata_map_components.dart';
import 'nano_siata_radar_sheet.dart';
import 'nano_siata_web_surface.dart';

export 'nano_siata_map_components.dart' show SiataLayer;

part 'nano_siata_floating_overlay.part.dart';

/// Ventana flotante interactiva PiP del mapa de lugares y clima en vivo.
class NanoSiataFloatingWindow extends StatefulWidget {
  const NanoSiataFloatingWindow({super.key, this.target});

  final NanoMapTarget? target;
  static const portalUrl = NanoSiataMapController.portalUrl;

  @override
  State<NanoSiataFloatingWindow> createState() =>
      _NanoSiataFloatingWindowState();
}

class _NanoSiataFloatingWindowState extends State<NanoSiataFloatingWindow> {
  final NanoSiataMapController _map = NanoSiataMapController();
  NanoFloatingMode _mode = NanoFloatingMode.window;
  SiataLayer _selectedLayer = SiataLayer.radar;
  Offset _position = const Offset(8, 100);
  int _progress = 0;
  bool _locationShared = false;

  Future<void> _locateUser() async {
    final ok = await _map.locateUser();
    if (ok && mounted) setState(() => _locationShared = true);
  }

  void _selectLayer(SiataLayer layer) {
    setState(() => _selectedLayer = layer);
    _map.selectLayer(layer);
  }

  void _expandToModal() {
    final target = widget.target;
    final ctx = context;
    NanoSiataFloatingOverlay.hide();
    NanoSiataRadarSheet.show(ctx, target: target);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final isPill = _mode == NanoFloatingMode.pill;
    final winWidth = isPill ? 224.0 : (size.width - 16);
    final winHeight = isPill ? 52.0 : (size.height * 0.58).clamp(360.0, 540.0);
    final clampedPos = Offset(
      _position.dx.clamp(
        8.0,
        (size.width - winWidth - 4).clamp(0.0, double.infinity),
      ),
      _position.dy.clamp(
        30.0,
        (size.height - winHeight - 20).clamp(0.0, double.infinity),
      ),
    );

    return Positioned(
      left: clampedPos.dx,
      top: clampedPos.dy,
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          onPanUpdate: (details) => setState(() => _position += details.delta),
          child: AnimatedContainer(
            duration: NanoMotion.adapt(context, NanoMotionDurations.hero),
            curve: NanoMotionCurves.glassSpring,
            width: winWidth,
            height: winHeight,
            child: GlassSurface(
              interactive: false,
              padding: EdgeInsets.zero,
              radius: isPill ? 26 : 24,
              blur: 20,
              opacity: isDark ? 0.88 : 0.95,
              child: isPill
                  ? _buildPill(scheme)
                  : _buildWindow(scheme, isDark),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPill(ColorScheme scheme) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Row(
      children: [
        Icon(Icons.map_outlined, size: 16, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            widget.target?.label ?? 'Mapa en vivo',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: scheme.onSurface),
          ),
        ),
        IconButton(
          tooltip: 'Restaurar',
          icon: const Icon(Icons.open_in_full_rounded, size: 16),
          onPressed: () => setState(() => _mode = NanoFloatingMode.window),
        ),
        const IconButton(tooltip: 'Cerrar', icon: Icon(Icons.close_rounded, size: 16), onPressed: NanoSiataFloatingOverlay.hide),
      ],
    ),
  );

  Widget _buildWindow(ColorScheme scheme, bool isDark) => Column(
    children: [
      NanoSiataCardHeader(
        title: widget.target?.label ?? 'Mapa Interactivo · PiP',
        subtitle: '',
        isDark: isDark,
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_full_rounded, size: 16),
            onPressed: _expandToModal,
            tooltip: 'Expandir a modal',
          ),
          IconButton(
            icon: const Icon(Icons.remove_rounded, size: 18),
            onPressed: () => setState(() => _mode = NanoFloatingMode.pill),
            tooltip: 'Minimizar a píldora',
          ),
          const IconButton(
            icon: Icon(Icons.close_rounded, size: 18),
            onPressed: NanoSiataFloatingOverlay.hide,
            tooltip: 'Cerrar',
          ),
        ],
      ),
      NanoSiataLayerBar(
        selectedLayer: _selectedLayer,
        onSelect: _selectLayer,
        isDark: isDark,
      ),
      if (_progress < 100)
        LinearProgressIndicator(
          value: _progress == 0 ? null : _progress / 100,
          minHeight: 2,
          color: scheme.onSurfaceVariant,
          backgroundColor: Colors.transparent,
        ),
      Expanded(
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              NanoSiataWebSurface(
                mapController: _map,
                target: widget.target,
                onProgressChanged: (p) {
                  if (mounted) setState(() => _progress = p);
                },
              ),
              Positioned(
                bottom: 10,
                right: 10,
                child: NanoSiataZoomHud(
                  isDark: isDark,
                  locationShared: _locationShared,
                  onZoomIn: _map.zoomIn,
                  onZoomOut: _map.zoomOut,
                  onLocate: _locateUser,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
