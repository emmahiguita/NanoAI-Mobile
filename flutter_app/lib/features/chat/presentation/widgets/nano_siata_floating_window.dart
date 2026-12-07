// nano_siata_floating_window.dart — Ventana PiP flotante arrastrable del mapa interactivo.
// QUÉ HACE: Permite mantener el mapa abierto en modo píldora o ventana flotante sobre el Chat.
// CÓMO FUNCIONA: Usa Overlay raíz, respeta tokens del tema y permite volver al modal completo.
// POR QUÉ: Conecta el modo PiP con el visor modal y tarjetas del Chat (< 199 líneas).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';

import '../../domain/nano_map_target.dart';
import 'nano_siata_map_components.dart';
import 'nano_siata_radar_sheet.dart';
import 'nano_siata_web_surface.dart';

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
  Offset _position = const Offset(8, 100);
  bool _dragging = false;
  int _progress = 0;
  bool _locationShared = false;

  void _setMode(NanoFloatingMode next) {
    HapticFeedback.selectionClick();
    setState(() => _mode = next);
  }

  Future<void> _locateUser() async {
    final ok = await _map.locateUser();
    if (ok && mounted) setState(() => _locationShared = true);
  }

  void _expandToModal() {
    final target = widget.target;
    final hostContext = Navigator.of(context, rootNavigator: true).context;
    NanoSiataFloatingOverlay.hide();
    NanoSiataRadarSheet.show(hostContext, target: target);
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isPill = _mode == NanoFloatingMode.pill;
    final winWidth =
        isPill ? 224.0 : (size.width > 640 ? 480.0 : size.width - pad.horizontal - 16);
    final winHeight = isPill ? 52.0 : (size.height * 0.58).clamp(360.0, 540.0);
    final clampedPos = NanoSiataFloatingOverlay.clampPosition(_position, size, pad, winWidth, winHeight);
    final animDuration = (_dragging || reduceMotion)
        ? Duration.zero
        : NanoMotion.adapt(context, NanoMotionDurations.hero);

    return AnimatedPositioned(
      duration: animDuration,
      curve: NanoMotionCurves.glassSpring,
      left: clampedPos.dx,
      top: clampedPos.dy,
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          onPanStart: (_) => setState(() => _dragging = true),
          onPanUpdate: (details) => setState(() => _position += details.delta),
          onPanEnd: (_) {
            HapticFeedback.selectionClick();
            setState(() {
              _dragging = false;
              _position = NanoSiataFloatingOverlay.snapToNearestEdge(_position, size, pad, winWidth);
            });
          },
          child: AnimatedContainer(
            duration: animDuration,
            curve: NanoMotionCurves.glassSpring,
            width: winWidth,
            height: winHeight,
            child: GlassSurface(
              interactive: false,
              padding: EdgeInsets.zero,
              radius: isPill ? 26 : 24,
              // Sin blur sobre el WebView expandido: evita caída de FPS y GPUAUX en Android/iOS.
              hasBackdropBlur: isPill,
              blur: isPill ? 20 : 0,
              opacity: isDark ? 0.94 : 0.98,
              child: isPill ? _buildPill(scheme) : _buildWindow(scheme, isDark),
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
          onPressed: () => _setMode(NanoFloatingMode.window),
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
            onPressed: () => _setMode(NanoFloatingMode.pill),
            tooltip: 'Minimizar a píldora',
          ),
          const IconButton(
            icon: Icon(Icons.close_rounded, size: 18),
            onPressed: NanoSiataFloatingOverlay.hide,
            tooltip: 'Cerrar',
          ),
        ],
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
                top: 78,
                right: 8,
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
