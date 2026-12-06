import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';

import '../../domain/nano_map_target.dart';
import 'nano_siata_floating_window.dart';
import 'nano_siata_map_components.dart';
import 'nano_siata_web_surface.dart';
import 'nano_siata_animation_dialog.dart';

part 'nano_siata_radar_sheet_controls.part.dart';

/// Visor modal Glass interactivo de mapa satelital y radar de lluvia.
///
/// Reutiliza `NanoSiataMapController`, `NanoSiataZoomHud` y `NanoSiataWebSurface`,
/// permitiendo buscar lugares/coordenadas, abrir ventana PiP o abrir en Maps externo.
class NanoSiataRadarSheet extends StatefulWidget {
  const NanoSiataRadarSheet({super.key, this.target});

  final NanoMapTarget? target;

  static const portalUrl = NanoSiataMapController.portalUrl;

  /// Abre el visor de mapa en ventana modal compacta sin barra superior vacía ni blur sobre WebView.
  static Future<void> show(BuildContext context, {NanoMapTarget? target}) {
    return showNanoGlassWindow(
      context: context,
      chrome: NanoWindowChrome.contentOwned,
      enableBackdropBlur: false,
      builder: (_) => NanoSiataRadarSheet(target: target),
    );
  }

  @override
  State<NanoSiataRadarSheet> createState() => _NanoSiataRadarSheetState();
}

class _NanoSiataRadarSheetState extends State<NanoSiataRadarSheet> {
  final NanoSiataMapController _map = NanoSiataMapController();
  final TextEditingController _searchController = TextEditingController();
  int _progress = 0;
  bool _locationShared = false;
  late bool _searchOpen;

  @override
  void initState() {
    super.initState();
    _map.lastTarget = widget.target;
    final initialQuery = widget.target?.query;
    _searchOpen = initialQuery != null && initialQuery.isNotEmpty;
    if (_searchOpen) {
      _searchController.text = initialQuery!;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() => setState(() => _searchOpen = !_searchOpen);

  Future<void> _locateUser() async {
    final ok = await _map.locateUser();
    if (ok && mounted) setState(() => _locationShared = true);
  }

  void _submitSearch() {
    final q = _searchController.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _searchOpen = false);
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
    final height = MediaQuery.sizeOf(context).height * 0.92;
    final surfaceBg = (colors.surface).withValues(alpha: isDark ? 0.96 : 0.98);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: surfaceBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: isDark ? 0.28 : 0.35),
            width: 0.8,
          ),
        ),
        child: Column(
          children: [
            _buildHeader(context, isDark, colors),
            if (_searchOpen) _buildSearchBar(scheme),
            if (_progress < 100)
              LinearProgressIndicator(
                value: _progress == 0 ? null : _progress / 100,
                minHeight: 2,
                color: isDark ? Colors.white54 : Colors.black54,
                backgroundColor: Colors.transparent,
              ),
            Expanded(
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
                    top: 52,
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
          ],
        ),
      ),
    );
  }
}
