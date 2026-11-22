import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

import '../../domain/nano_map_target.dart';
import 'nano_siata_floating_window.dart';
import 'nano_siata_map_components.dart';
import 'nano_siata_web_surface.dart';

part 'nano_siata_radar_sheet_controls.part.dart';

/// Visor modal Glass interactivo de mapas (explorador de lugares y radar climático).
///
/// Reutiliza `NanoSiataMapController`, `NanoSiataLayerBar`, `NanoSiataZoomHud`
/// y `NanoSiataWebSurface`, permitiendo buscar lugares, saltar a ventana flotante
/// PiP (`NanoSiataFloatingOverlay`) o abrir la ruta en Maps externo.
class NanoSiataRadarSheet extends StatefulWidget {
  const NanoSiataRadarSheet({super.key, this.target});

  final NanoMapTarget? target;

  static const portalUrl = NanoSiataMapController.portalUrl;

  /// Abre el visor de mapa dentro de la ventana modal translúcida de Nano.
  static Future<void> show(BuildContext context, {NanoMapTarget? target}) {
    return showNanoGlassWindow(
      context: context,
      builder: (_) => NanoSiataRadarSheet(target: target),
    );
  }

  @override
  State<NanoSiataRadarSheet> createState() => _NanoSiataRadarSheetState();
}

class _NanoSiataRadarSheetState extends State<NanoSiataRadarSheet> {
  final NanoSiataMapController _map = NanoSiataMapController();
  final TextEditingController _searchController = TextEditingController();
  SiataLayer _selectedLayer = SiataLayer.radar;
  int _progress = 0;
  bool _locationShared = false;

  @override
  void initState() {
    super.initState();
    _map.lastTarget = widget.target;
    final initialQuery = widget.target?.query;
    if (initialQuery != null && initialQuery.isNotEmpty) {
      _searchController.text = initialQuery;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _locateUser() async {
    final ok = await _map.locateUser();
    if (ok && mounted) setState(() => _locationShared = true);
  }

  void _selectLayer(SiataLayer layer) {
    setState(() => _selectedLayer = layer);
    _map.selectLayer(layer);
  }

  void _submitSearch() {
    final q = _searchController.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    _map.searchPlace(q);
  }

  void _openFloatingPip() {
    final hostContext = Navigator.of(context, rootNavigator: true).context;
    Navigator.of(context).pop();
    NanoSiataFloatingOverlay.show(hostContext, target: widget.target);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final scheme = Theme.of(context).colorScheme;
    final height = MediaQuery.sizeOf(context).height * 0.84;

    return SizedBox(
      height: height,
      child: Column(
        children: [
          _buildHeader(context, isDark, colors),
          _buildSearchBar(scheme),
          NanoSiataLayerBar(
            selectedLayer: _selectedLayer,
            onSelect: _selectLayer,
            isDark: isDark,
          ),
          if (_progress < 100)
            LinearProgressIndicator(
              value: _progress == 0 ? null : _progress / 100,
              minHeight: 2,
              color: isDark ? Colors.white54 : Colors.black54,
              backgroundColor: Colors.transparent,
            ),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NanoSiataWebSurface(
                    mapController: _map,
                    target: widget.target,
                    onLocationChanged: (ok) {
                      if (mounted) setState(() => _locationShared = ok);
                    },
                    onProgressChanged: (p) {
                      if (mounted) setState(() => _progress = p);
                    },
                  ),
                  Positioned(
                    bottom: 16,
                    right: 14,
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
      ),
    );
  }
}
