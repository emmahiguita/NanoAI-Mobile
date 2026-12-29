import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/features/browser/domain/browser_tab_model.dart';
import 'package:nanoai/features/browser/infrastructure/browser_scripts.dart';
import '../../domain/browser_zoom_range.dart';
import 'browser_floating_panel.dart';
import 'browser_zoom_layout_toggle.dart';
import 'browser_zoom_quick_scales.dart';

/// QUÉ HACE:
/// Panel flotante Material 3 Expressive de escala libre (5%–500%) y distribución
/// dual ("Columna" centrada vs "En cuadro" de esquina a esquina) por pestaña.
///
/// CÓMO FUNCIONA:
/// Coordina [BrowserZoomStepRow], un `Slider` con emisión suavizada y [BrowserZoomQuickScales]
/// para aplicar escala y modo mosaico en vivo sin recargar la página.
///
/// POR QUÉ EXISTE:
/// Ofrece control ergonómico de zoom y aprovechamiento visual completo (< 160 líneas).
class BrowserZoomSheet extends StatefulWidget {
  const BrowserZoomSheet({
    super.key,
    required this.tab,
    required this.currentZoom,
    required this.controller,
    required this.onZoomChanged,
    this.onGridViewChanged,
  });
  final BrowserTabModel tab;
  final double currentZoom;
  final InAppWebViewController? controller;
  final ValueChanged<double> onZoomChanged;
  final ValueChanged<bool>? onGridViewChanged;

  static Future<void> show({
    required BuildContext context,
    required BrowserTabModel tab,
    required double currentZoom,
    required InAppWebViewController? controller,
    required ValueChanged<double> onZoomChanged,
    ValueChanged<bool>? onGridViewChanged,
  }) => showBrowserFloatingPanel<void>(
    context: context,
    builder: (_) => BrowserZoomSheet(
      tab: tab,
      currentZoom: currentZoom,
      controller: controller,
      onZoomChanged: onZoomChanged,
      onGridViewChanged: onGridViewChanged,
    ),
  );

  @override
  State<BrowserZoomSheet> createState() => _BrowserZoomSheetState();
}

class _BrowserZoomSheetState extends State<BrowserZoomSheet> {
  late double _zoom;
  late double _lastEmittedZoom;
  late bool _isGridView;
  bool _adapting = false;
  int _zoomRevision = 0;

  @override
  void initState() {
    super.initState();
    _zoom = BrowserZoomRange.normalize(widget.currentZoom);
    _lastEmittedZoom = _zoom;
    _isGridView = widget.tab.isGridView;
  }

  void _applyZoom(double value) {
    if (!mounted) return;
    ++_zoomRevision;
    final scale = BrowserZoomRange.normalize(value);
    setState(() => _zoom = scale);
    _lastEmittedZoom = scale;
    widget.onZoomChanged(scale);
  }

  void _applyGridView(bool enabled) {
    if (!mounted) return;
    setState(() => _isGridView = enabled);
    widget.onGridViewChanged?.call(enabled);
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _adapt({bool mobile = false}) async {
    final controller = widget.controller;
    if (controller == null) {
      _showMessage('Abre una página web para adaptar la vista.');
      return;
    }
    if (_adapting) return;
    final revision = _zoomRevision;
    setState(() => _adapting = true);
    try {
      final result = await controller.evaluateJavascript(
        source: mobile
            ? BrowserScripts.platformMobileViewportAdapterScript
            : BrowserScripts.fitToScreenOverviewScript,
      );
      if (!mounted || revision != _zoomRevision) return;
      if (mobile) {
        _applyZoom(BrowserZoomRange.normal);
      } else if (result is num && result.isFinite) {
        _applyZoom(result.toDouble());
      }
    } catch (_) {
      _showMessage('La página ya no está disponible.');
    } finally {
      if (mounted) setState(() => _adapting = false);
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    primary: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrowserFloatingHeader(
          title: 'Zoom y vista de página',
          subtitle: widget.tab.title,
          icon: Icons.text_fields_rounded,
        ),
        BrowserZoomStepRow(zoom: _zoom, onApplyZoom: _applyZoom),
        Slider(
          value: _zoom,
          min: BrowserZoomRange.minimum,
          max: BrowserZoomRange.maximum,
          label: '${(_zoom * 100).round()}%',
          onChanged: (value) {
            final normalized = BrowserZoomRange.normalize(value);
            setState(() { ++_zoomRevision; _zoom = normalized; });
            final step = Theme.of(context).platform == TargetPlatform.iOS ? 0.08 : 0.02;
            if ((normalized - _lastEmittedZoom).abs() >= step) {
              _lastEmittedZoom = normalized;
              widget.onZoomChanged(normalized);
            }
          },
          onChangeEnd: _applyZoom,
        ),
        IgnorePointer(
          ignoring: _adapting,
          child: BrowserZoomQuickScales(
            currentZoom: _zoom,
            isGridView: _isGridView,
            onSelectScale: _applyZoom,
            onGridViewChanged:
                widget.onGridViewChanged == null ? null : _applyGridView,
            onFitToScreen: _adapt,
            onMobileAdapt: () => _adapt(mobile: true),
          ),
        ),
      ],
    ),
  );
}
