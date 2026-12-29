// nano_siata_radar_card.dart — Tarjeta de clima real, sector consultado y cámara en vivo.
// QUÉ HACE: Muestra clima real, coordenadas GPS o del sector consultado, consenso multi-base,
//           foto en vivo de la cámara más cercana y acceso al mapa meteorológico.
// CÓMO FUNCIONA: Si `sourceText` incluye `Coordenadas:` de un sector pedido (ej. Bello),
//                consulta ese sector; si no, usa el GPS actual del dispositivo.
// POR QUÉ EXISTE: Coordina Chat y mapa con datos reales sin depender de LLM (< 200 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/services/ambient_context_service.dart';
import 'package:nanoai/core/services/device_location_service.dart';
import 'package:nanoai/core/services/open_meteo_weather_client.dart';
import 'package:nanoai/core/services/weather/rain_eta_models.dart';
import 'package:nanoai/core/services/weather/siata_live_client.dart';
import 'package:nanoai/core/services/weather/siata_live_models.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';

import '../../domain/nano_map_target.dart';
import 'nano_siata_live_camera_preview.dart';
import 'nano_siata_map_components.dart';
import 'nano_siata_radar_sheet.dart';

/// Tarjeta compacta de clima real, sector/GPS y cámara SIATA en vivo en el Chat.
class NanoSiataRadarCard extends StatefulWidget {
  const NanoSiataRadarCard({super.key, this.sourceText});

  final String? sourceText;
  static const portalUrl = NanoSiataMapController.portalUrl;

  static bool shouldShow(String text) {
    final n = text.toLowerCase().replaceAll('í', 'i').replaceAll('á', 'a').replaceAll('é', 'e').replaceAll('ó', 'o').replaceAll('ú', 'u');
    final mentionsArea = n.contains('medellin') || n.contains('valle de aburra') || n.contains('siata') || n.contains('sector consultado:');
    final mentionsRain = RegExp(r'\b(?:lluvia|llueve|lloviendo|llover|precipitacion|clima|tormenta|radar|camara)\b').hasMatch(n);
    return mentionsArea && (mentionsRain || n.contains('siata'));
  }

  @override
  State<NanoSiataRadarCard> createState() => _NanoSiataRadarCardState();
}

class _NanoSiataRadarCardState extends State<NanoSiataRadarCard> {
  static final _coordsRx = RegExp(r'Coordenadas:\s*(-?\d+\.\d+)\s*,\s*(-?\d+\.\d+)');
  static final _sectorRx = RegExp(r'Sector consultado:\s*([^\n\.]+)');

  AmbientContext? _ambient;
  DeviceLocationFix? _fix;
  NanoMapTarget? _requestedTarget;
  RainEtaResult? _rainEta;
  String? _consensusSummary;
  String? _probabilityLine;
  String? _windCloudLine;
  int _camNonce = DateTime.now().millisecondsSinceEpoch;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRealData();
  }

  @override
  void didUpdateWidget(covariant NanoSiataRadarCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sourceText != widget.sourceText) _loadRealData();
  }

  NanoMapTarget? _parseTarget() {
    final text = widget.sourceText;
    if (text == null || !text.contains('Sector consultado:')) return null;
    final cm = _coordsRx.firstMatch(text);
    if (cm == null) return null;
    final lat = double.tryParse(cm.group(1)!), lon = double.tryParse(cm.group(2)!);
    if (lat == null || lon == null) return null;
    final sm = _sectorRx.firstMatch(text);
    return NanoMapTarget(
      label: sm?.group(1)?.trim() ?? 'Sector consultado',
      latitude: lat,
      longitude: lon,
      mode: NanoMapMode.weatherRadar,
    );
  }

  Future<void> _loadRealData({bool forceRefresh = false}) async {
    if (mounted) setState(() => _loading = true);
    final reqTarget = forceRefresh ? null : _parseTarget();
    final fix = reqTarget == null ? await DeviceLocationService.instance.locateOnce() : null;
    final lat = reqTarget?.latitude ?? fix?.latitude;
    final lon = reqTarget?.longitude ?? fix?.longitude;
    final ambient = reqTarget != null
        ? await OpenMeteoWeatherClient.fetch('${reqTarget.latitude},${reqTarget.longitude}', requestedLabel: reqTarget.label)
        : await AmbientContextService.instance.getOrFetchForDevice(forceRefresh: forceRefresh);
    final siata = (lat != null && lon != null && SiataZoneCatalog.isInValleDeAburra(lat, lon))
        ? await SiataLiveClient.fetchSnapshot(lat: lat, lon: lon, forceRefresh: forceRefresh)
        : null;
    if (!mounted) return;
    setState(() {
      _requestedTarget = reqTarget;
      _fix = fix;
      _ambient = ambient ?? AmbientContextService.instance.latestForUi;
      _rainEta = siata?.rainEta;
      _consensusSummary = siata?.consensus?.summary;
      final an = siata?.analysis;
      _probabilityLine = an != null ? 'Prob. ${an.probabilityPct}% (${an.probabilityLevel})' : null;
      _windCloudLine = an != null ? '${an.cloudSystem} · ${an.windSummary}' : null;
      _camNonce = DateTime.now().millisecondsSinceEpoch;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final area = _requestedTarget?.label ??
        (_ambient?.providerArea.isNotEmpty == true ? _ambient!.providerArea : (_ambient?.location ?? 'Ubicación actual'));
    final coords = _requestedTarget != null
        ? '${_requestedTarget!.latitude!.toStringAsFixed(4)}, ${_requestedTarget!.longitude!.toStringAsFixed(4)} · Sector consultado'
        : (_fix == null ? (_loading ? 'Obteniendo ubicación…' : 'GPS pendiente de permiso') : '${_fix!.latitude.toStringAsFixed(4)}, ${_fix!.longitude.toStringAsFixed(4)} · ±${_fix!.accuracyMeters.round()} m');
    final weatherLine = _ambient?.weather.isNotEmpty == true ? _ambient!.weather : (_loading ? 'Consultando clima real…' : 'Sin datos meteorológicos');
    final neutralStyle = NanoSiataLiveCameraPreview.neutralButtonStyle(colors);

    return Semantics(
      label: 'Resumen de clima real y acceso al mapa meteorológico',
      child: GlassSurface(
        interactive: false,
        width: double.infinity,
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : NanoMotionDurations.emphasized,
          curve: NanoMotionCurves.emphasized,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.primary.withValues(alpha: 0.14),
                    ),
                    child: Icon(Icons.radar_rounded, size: 16, color: colors.primary),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text('Radar de lluvia y nubes', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Inter', fontSize: 13.5, letterSpacing: -0.2, fontWeight: FontWeight.w700, color: colors.onSurface)),
                  ),
                  if (_loading) SizedBox.square(dimension: 13, child: CircularProgressIndicator(strokeWidth: 1.8, color: colors.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 6),
              Text('$area · $weatherLine', style: TextStyle(fontFamily: 'Inter', fontSize: 12.5, color: colors.onSurface, fontWeight: FontWeight.w500)),
              const SizedBox(height: 3),
              Text(
                _ambient?.observationTime.isNotEmpty == true ? '$coords · Observado ${_ambient!.observationTime}' : coords,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: colors.onSurfaceVariant),
              ),
              if (_rainEta != null)
                NanoSiataLiveCameraPreview(
                  eta: _rainEta!,
                  cacheNonce: _camNonce,
                  consensusSummary: _consensusSummary,
                  probabilityLine: _probabilityLine,
                  windCloudLine: _windCloudLine,
                ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : () => _loadRealData(forceRefresh: true),
                      icon: Icon(CupertinoIcons.location, size: 13, color: colors.onSurface),
                      label: const Text('Mi sector GPS', maxLines: 1, overflow: TextOverflow.ellipsis),
                      style: neutralStyle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => NanoSiataRadarSheet.show(context, target: _requestedTarget),
                      icon: Icon(Icons.map_outlined, size: 14, color: colors.onSurface),
                      label: const Text('Mapa del clima', maxLines: 1, overflow: TextOverflow.ellipsis),
                      style: neutralStyle,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
