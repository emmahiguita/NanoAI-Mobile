// nano_siata_web_surface.dart — Superficie WebView multiplataforma para mapas interactivos.
// QUÉ HACE: Resuelve destino/GPS, monta Leaflet en Android e iOS y reporta errores de red con reintento.
// POR QUÉ: Habilita mapas generales y meteorológicos sin publicidad ni pantallas en blanco (< 199 líneas).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/services/ambient_context_service.dart';
import 'package:nanoai/core/services/device_location_service.dart';

import '../../domain/nano_map_target.dart';
import '../../../browser/infrastructure/browser_security_firewall.dart';
import 'nano_siata_injection.dart';
import 'nano_siata_map_components.dart';

export 'nano_siata_card_header.dart';

/// Superficie WebView que renderiza el mapa centrado en [target] o en el GPS del teléfono.
class NanoSiataWebSurface extends StatefulWidget {
  const NanoSiataWebSurface({
    super.key,
    required this.mapController,
    required this.onProgressChanged,
    this.target,
    this.keepAlive,
    this.onLocationChanged,
    this.onError,
  });

  final NanoSiataMapController mapController;
  final ValueChanged<int> onProgressChanged;
  final NanoMapTarget? target;
  final InAppWebViewKeepAlive? keepAlive;
  final ValueChanged<bool>? onLocationChanged;
  final ValueChanged<String?>? onError;

  static bool get canMountNativeWebView =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS) &&
      InAppWebViewPlatform.instance != null;

  @override
  State<NanoSiataWebSurface> createState() => _NanoSiataWebSurfaceState();
}

class _NanoSiataWebSurfaceState extends State<NanoSiataWebSurface> {
  double _lat = 6.2442;
  double _lon = -75.5812;
  double? _acc;
  String _areaLabel = 'Ubicación actual';
  bool _resolved = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    final target = widget.target;
    if (target != null && target.hasCoordinates) {
      if (!mounted) return;
      setState(() {
        _lat = target.latitude!;
        _lon = target.longitude!;
        _areaLabel = target.label;
        _resolved = true;
      });
      widget.mapController.lastTarget = target;
      return;
    }

    final fix = await DeviceLocationService.instance.locateOnce();
    final ambient =
        AmbientContextService.instance.latestForUi ??
        await AmbientContextService.instance.getOrFetchForDevice();
    if (!mounted) return;
    setState(() {
      if (fix != null) {
        _lat = fix.latitude;
        _lon = fix.longitude;
        _acc = fix.accuracyMeters;
        widget.onLocationChanged?.call(true);
      }
      if (target != null && target.label.trim().isNotEmpty) {
        _areaLabel = target.label;
      } else if (ambient != null && !ambient.isEmpty) {
        _areaLabel = ambient.providerArea.isNotEmpty
            ? ambient.providerArea
            : ambient.location;
      }
      _resolved = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!NanoSiataWebSurface.canMountNativeWebView) {
      return ColoredBox(
        color: scheme.surfaceContainerLowest,
        child: const Center(child: Text('Mapa interactivo disponible en Android e iOS')),
      );
    }
    if (!_resolved) {
      return ColoredBox(
        color: scheme.surfaceContainerLowest,
        child: const Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }

    final html = NanoSiataInjection.buildRealWeatherMapHtml(
      lat: _lat, lon: _lon, accuracyMeters: _acc, isDark: isDark, areaLabel: _areaLabel,
      initialQuery: widget.target?.hasCoordinates == true ? null : widget.target?.query,
      weatherMode: widget.target?.isWeatherMode ?? true,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        InAppWebView(
          keepAlive: widget.keepAlive,
          initialData: InAppWebViewInitialData(
            data: html,
            baseUrl: WebUri('https://api.open-meteo.com/'),
          ),
          initialSettings: BrowserSecurityFirewall.createWebViewSettings(
            enableGeolocation: true,
          ),
          gestureRecognizers: {
            Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
            Factory<ScaleGestureRecognizer>(() => ScaleGestureRecognizer()),
            Factory<PanGestureRecognizer>(() => PanGestureRecognizer()),
          },
          onWebViewCreated: (c) => widget.mapController.webController = c,
          onProgressChanged: (c, progress) => widget.onProgressChanged(progress),
          onLoadStop: (c, _) {
            if (_loadError != null && mounted) setState(() => _loadError = null);
            NanoSiataInjection.inject(c);
          },
          onReceivedError: (_, req, err) {
            if (req.isForMainFrame == true && mounted) {
              setState(() => _loadError = err.description);
              widget.onError?.call(err.description);
            }
          },
          shouldOverrideUrlLoading: (_, action) async {
            final url = action.request.url?.toString() ?? '';
            return BrowserSecurityFirewall.isAllowedUrl(url)
                ? NavigationActionPolicy.ALLOW
                : NavigationActionPolicy.CANCEL;
          },
        ),
        if (_loadError != null) _buildErrorBanner(scheme),
      ],
    );
  }

  Widget _buildErrorBanner(ColorScheme scheme) => Positioned(
    top: 8,
    left: 12,
    right: 12,
    child: Material(
      color: scheme.errorContainer,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.wifi_off_rounded, size: 16, color: scheme.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Error al cargar capa de mapa: $_loadError',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: scheme.onErrorContainer),
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() => _loadError = null);
                widget.mapController.reload();
              },
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    ),
  );
}
