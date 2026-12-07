// nano_siata_web_surface.dart — Superficie WebView del motor meteorológico unificado.
// QUÉ HACE: Resuelve la coordenada inicial (target o GPS), construye el HTML MapLibre único
//           y conecta el ciclo de vida del WebView con `NanoSiataMapController`.
// CÓMO FUNCIONA: Delega el puente JS `nanoFetchSiata` al controlador y filtra URLs con el firewall.
// POR QUÉ EXISTE: Aísla el widget Flutter del WebView manteniendo < 200 líneas.
library;

import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/services/ambient_context_service.dart';
import 'package:nanoai/core/services/device_location_service.dart';
import 'package:nanoai/core/services/weather/siata_live_client.dart';
import 'package:nanoai/core/services/weather/siata_live_models.dart';

import '../../domain/nano_map_target.dart';
import '../../../browser/infrastructure/browser_security_firewall.dart';
import 'nano_siata_error_banner.dart';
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
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux) &&
      InAppWebViewPlatform.instance != null;

  @override
  State<NanoSiataWebSurface> createState() => _NanoSiataWebSurfaceState();
}

class _NanoSiataWebSurfaceState extends State<NanoSiataWebSurface> {
  // Centro regional neutral solo para vista panorámica cuando no existe fix GPS.
  double _lat = 4.5709;
  double _lon = -74.2973;
  double? _acc;
  bool _hasLocationFix = false;
  String _areaLabel = 'Ubicación no disponible';
  bool _resolved = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  @override
  void dispose() {
    widget.mapController.dispose();
    super.dispose();
  }

  /// Prioriza GPS real en modo clima y usa destino fijo solo para búsquedas de lugares.
  Future<void> _initLocation() async {
    final target = widget.target;
    final placeOnly = target != null &&
        (target.hasCoordinates || (Platform.isWindows && target.query?.isNotEmpty == true));
    if (placeOnly) {
      if (!mounted) return;
      setState(() {
        _lat = target.latitude ?? _lat;
        _lon = target.longitude ?? _lon;
        _hasLocationFix = target.hasCoordinates;
        _areaLabel = target.label;
        _resolved = true;
      });
      widget.mapController.lastTarget = target;
      return;
    }
    final fix = await DeviceLocationService.instance.locateOnce();
    final ambient = Platform.isWindows ? null : AmbientContextService.instance.latestForUi;
    final resolvedLat = fix?.latitude ?? target?.latitude ?? _lat;
    final resolvedLon = fix?.longitude ?? target?.longitude ?? _lon;
    if (SiataZoneCatalog.isInValleDeAburra(resolvedLat, resolvedLon)) {
      unawaited(SiataLiveClient.fetchSnapshot(lat: resolvedLat, lon: resolvedLon));
    }
    if (!mounted) return;
    setState(() {
      if (fix != null) {
        _lat = fix.latitude;
        _lon = fix.longitude;
        _acc = fix.accuracyMeters;
        _hasLocationFix = true;
        widget.onLocationChanged?.call(true);
      } else if (target != null && target.hasCoordinates) {
        _lat = target.latitude!;
        _lon = target.longitude!;
        _hasLocationFix = true;
      } else {
        _hasLocationFix = false;
        widget.onLocationChanged?.call(false);
      }
      _areaLabel = Platform.isWindows && fix != null
          ? 'Ubicación de Windows'
          : (fix != null && ambient != null && !ambient.isEmpty
                ? (ambient.providerArea.isNotEmpty ? ambient.providerArea : ambient.location)
                : (target != null && target.label.trim().isNotEmpty ? target.label : 'Ubicación no disponible'));
      _resolved = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!NanoSiataWebSurface.canMountNativeWebView) {
      return ColoredBox(color: scheme.surfaceContainerLowest, child: const Center(child: Text('Mapa interactivo disponible en Android e iOS')));
    }
    if (!_resolved) {
      return ColoredBox(color: scheme.surfaceContainerLowest, child: const Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))));
    }

    final html = NanoSiataInjection.buildRealWeatherMapHtml(
      lat: _lat, lon: _lon, hasLocationFix: _hasLocationFix, accuracyMeters: _acc,
      isDark: isDark, areaLabel: _areaLabel,
      initialQuery: widget.target?.hasCoordinates == true ? null : widget.target?.query,
      weatherMode: widget.target?.isWeatherMode ?? true,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        InAppWebView(
          // En Windows WebView2 se omite keepAlive para evitar fuga HWND/TypeError del plugin.
          keepAlive: Platform.isWindows ? null : widget.keepAlive,
          initialData: InAppWebViewInitialData(data: html, baseUrl: WebUri('https://api.open-meteo.com/')),
          initialSettings: BrowserSecurityFirewall.createWebViewSettings(
            isDesktopMode: Platform.isWindows || Platform.isLinux || Platform.isMacOS,
            enableGeolocation: true,
            enableAdBlock: false,
          ),
          gestureRecognizers: _gestureRecognizers,
          onWebViewCreated: (c) => widget.mapController.attachWebView(c, fallbackLat: _lat, fallbackLon: _lon),
          onProgressChanged: (_, p) => widget.onProgressChanged(p),
          onLoadStop: (c, _) {
            if (_loadError != null && mounted) setState(() => _loadError = null);
            NanoSiataInjection.inject(c);
            widget.mapController.refreshSiata(_lat, _lon);
          },
          onReceivedError: (_, req, err) {
            if (req.isForMainFrame == true && mounted) {
              setState(() => _loadError = err.description);
              widget.onError?.call(err.description);
            }
          },
          shouldOverrideUrlLoading: (_, action) async {
            final url = action.request.url?.toString().trim() ?? '';
            if (url.isEmpty || url == 'about:blank' || url == 'about:srcdoc') {
              return NavigationActionPolicy.ALLOW;
            }
            return BrowserSecurityFirewall.isAllowedUrl(url)
                ? NavigationActionPolicy.ALLOW
                : NavigationActionPolicy.CANCEL;
          },
        ),
        if (_loadError != null)
          NanoSiataErrorBanner(
            error: _loadError!,
            onRetry: () {
              setState(() => _loadError = null);
              widget.mapController.reload();
            },
          ),
      ],
    );
  }

  // EagerGestureRecognizer único para que MapLibre reciba pinch/pan sin peleas en el gesture arena.
  static final Set<Factory<OneSequenceGestureRecognizer>> _gestureRecognizers =
      Platform.isWindows
          ? const <Factory<OneSequenceGestureRecognizer>>{}
          : {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())};
}
