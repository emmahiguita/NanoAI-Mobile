import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/features/browser/domain/browser_tab_model.dart';
import 'package:nanoai/features/browser/infrastructure/browser_scripts.dart';
import '../../domain/browser_zoom_range.dart';
import 'browser_zoom_quick_scales.dart';
import 'browser_floating_panel.dart';

/// QUÉ HACE:
/// Control Material de escala libre por pestaña para Nano Browser.
///
/// CÓMO FUNCIONA:
/// Slider continuo libre desde 5% hasta 500% sin divisiones rígidas, permitiendo
/// reducción extrema (menor de 30%, 20%, 10%, 5%) y previsualización en tiempo real.
///
/// POR QUÉ:
/// Ofrece ajuste milimétrico libre para adaptar páginas web de cualquier tamaño (< 175 líneas).
class BrowserZoomSheet extends StatefulWidget {
  const BrowserZoomSheet({
    super.key,
    required this.tab,
    required this.currentZoom,
    required this.controller,
    required this.onZoomChanged,
  });
  final BrowserTabModel tab;
  final double currentZoom;
  final InAppWebViewController? controller;
  final ValueChanged<double> onZoomChanged;

  /// Abre los controles del zoom en el panel compartido del navegador.
  static Future<void> show({
    required BuildContext context,
    required BrowserTabModel tab,
    required double currentZoom,
    required InAppWebViewController? controller,
    required ValueChanged<double> onZoomChanged,
  }) => showBrowserFloatingPanel<void>(
    context: context,
    builder: (_) => BrowserZoomSheet(
      tab: tab,
      currentZoom: currentZoom,
      controller: controller,
      onZoomChanged: onZoomChanged,
    ),
  );

  @override
  State<BrowserZoomSheet> createState() => _BrowserZoomSheetState();
}

class _BrowserZoomSheetState extends State<BrowserZoomSheet> {
  late double _zoom;
  bool _adapting = false;
  int _zoomRevision = 0;

  @override
  void initState() {
    super.initState();
    _zoom = BrowserZoomRange.normalize(widget.currentZoom);
  }

  /// Aplica a la pestaña la escala elegida, con los límites del motor.
  void _applyZoom(double value) {
    if (!mounted) return;
    ++_zoomRevision;
    final scale = BrowserZoomRange.normalize(value);
    setState(() => _zoom = scale);
    widget.onZoomChanged(scale);
  }

  /// Aplica la medición solo si el usuario no eligió otro zoom mientras esperaba.
  Future<void> _adapt({bool mobile = false}) async {
    final controller = widget.controller;
    if (controller == null || _adapting) return;
    final revision = _zoomRevision;
    setState(() => _adapting = true);
    try {
      final result = await controller.evaluateJavascript(
        source: mobile
            ? BrowserScripts.mobileViewportAdapterScript
            : BrowserScripts.fitToScreenOverviewScript,
      );
      if (!mounted || revision != _zoomRevision) return;
      if (!mobile && result is num && result.isFinite) {
        _applyZoom(result.toDouble());
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('La página ya no está disponible.')),
        );
      }
    } finally {
      if (mounted) setState(() => _adapting = false);
    }
  }

  /// Permite desplazar los controles en horizontal o con letra ampliada.
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    primary: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrowserFloatingHeader(
          title: 'Zoom de página',
          subtitle: widget.tab.title,
          icon: Icons.text_fields_rounded,
        ),
        Row(
          children: [
            Semantics(
              label: 'Reducir zoom',
              button: true,
              child: IconButton(
                onPressed: _zoom > BrowserZoomRange.minimum
                    ? () => _applyZoom(_zoom - (_zoom <= 0.15 ? 0.02 : 0.05))
                    : null,
                icon: const Icon(Icons.remove_rounded),
              ),
            ),
            Expanded(
              child: Text(
                '${(_zoom * 100).round()}%',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Semantics(
              label: 'Ampliar zoom',
              button: true,
              child: IconButton(
                onPressed: _zoom < BrowserZoomRange.maximum
                    ? () => _applyZoom(_zoom + 0.05)
                    : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ),
          ],
        ),
        Slider(
          value: _zoom,
          min: BrowserZoomRange.minimum,
          max: BrowserZoomRange.maximum,
          label: '${(_zoom * 100).round()}%',
          onChanged: (value) => setState(() {
            ++_zoomRevision;
            _zoom = value;
          }),
          onChangeEnd: _applyZoom,
        ),
        IgnorePointer(
          ignoring: _adapting,
          child: BrowserZoomQuickScales(
            currentZoom: _zoom,
            onSelectScale: _applyZoom,
            onFitToScreen: _adapt,
            onMobileAdapt: () => _adapt(mobile: true),
          ),
        ),
      ],
    ),
  );
}
