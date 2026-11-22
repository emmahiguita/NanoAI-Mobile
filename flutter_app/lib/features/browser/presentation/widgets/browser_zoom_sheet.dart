import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/features/browser/domain/browser_tab_model.dart';
import 'package:nanoai/features/browser/infrastructure/browser_scripts.dart';
import '../../domain/browser_zoom_range.dart';
import 'browser_zoom_quick_scales.dart';
import 'browser_floating_panel.dart';

/// Control Material 3 Expressive de escala libre por pestaña (5%–500%).
/// Previsualiza en vivo al arrastrar, permite tocar para 100% y adapta a móvil/pantalla.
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
    if (controller == null) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('Abre una página web para adaptar la vista.')),
        );
      }
      return;
    }
    if (_adapting) return;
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
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: (_zoom - 1.0).abs() > 0.01 ? () => _applyZoom(1.0) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${(_zoom * 100).round()}%',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if ((_zoom - 1.0).abs() > 0.01)
                        Text(
                          'Toca para 100%',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                    ],
                  ),
                ),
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
          // Previsualización en tiempo real suavizada (evita inundar el WebView
          // en cada píxel mientras garantiza respuesta inmediata al arrastrar).
          onChanged: (value) {
            final normalized = BrowserZoomRange.normalize(value);
            final delta = (normalized - _zoom).abs();
            setState(() {
              ++_zoomRevision;
              _zoom = normalized;
            });
            if (delta >= 0.02) widget.onZoomChanged(normalized);
          },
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
