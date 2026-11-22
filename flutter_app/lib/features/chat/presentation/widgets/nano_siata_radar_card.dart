// nano_siata_radar_card.dart — Tarjeta sobria de clima real, GPS y acceso al mapa meteorológico.
// QUÉ HACE: Muestra datos reales de clima y coordenadas GPS con botones monocromáticos sin colores chillones.
// POR QUÉ: Sustituye botones azules estridentes y abre el mapa meteorológico libre de publicidad (< 199 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/services/ambient_context_service.dart';
import 'package:nanoai/core/services/device_location_service.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';

import 'nano_siata_map_components.dart';
import 'nano_siata_radar_sheet.dart';

/// Tarjeta compacta de clima real, ubicación GPS y acceso limpio al mapa meteorológico.
class NanoSiataRadarCard extends StatefulWidget {
  const NanoSiataRadarCard({super.key});

  static const portalUrl = NanoSiataMapController.portalUrl;

  static bool shouldShow(String text) {
    final normalized = text
        .toLowerCase()
        .replaceAll('í', 'i')
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u');
    final mentionsArea =
        normalized.contains('medellin') ||
        normalized.contains('valle de aburra') ||
        normalized.contains('siata');
    final mentionsRain = RegExp(
      r'\b(?:lluvia|llueve|lloviendo|llover|precipitacion|clima|tormenta|radar)\b',
    ).hasMatch(normalized);
    return mentionsArea && (mentionsRain || normalized.contains('siata'));
  }

  @override
  State<NanoSiataRadarCard> createState() => _NanoSiataRadarCardState();
}

class _NanoSiataRadarCardState extends State<NanoSiataRadarCard> {
  AmbientContext? _ambient;
  DeviceLocationFix? _fix;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRealData();
  }

  Future<void> _loadRealData() async {
    if (mounted) setState(() => _loading = true);
    final fix = await DeviceLocationService.instance.locateOnce();
    final ambient = await AmbientContextService.instance.getOrFetchForDevice();
    if (!mounted) return;
    setState(() {
      _fix = fix;
      _ambient = ambient ?? AmbientContextService.instance.latestForUi;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final area = _ambient?.providerArea.isNotEmpty == true
        ? _ambient!.providerArea
        : (_ambient?.location ?? 'Ubicación actual');
    final coords = _fix == null
        ? 'GPS pendiente de permiso'
        : '${_fix!.latitude.toStringAsFixed(4)}, ${_fix!.longitude.toStringAsFixed(4)}'
            ' · ±${_fix!.accuracyMeters.round()} m';
    final weatherLine = _ambient?.weather.isNotEmpty == true
        ? _ambient!.weather
        : (_loading ? 'Consultando datos reales del clima…' : 'Sin datos meteorológicos');
    final neutralButtonStyle = OutlinedButton.styleFrom(
      foregroundColor: colors.onSurface,
      backgroundColor: colors.onSurface.withValues(alpha: 0.06),
      side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.38)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      minimumSize: const Size(0, 34),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      textStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
      ),
    );

    return Semantics(
      label: 'Resumen de clima real y acceso al mapa meteorológico',
      child: GlassSurface(
        interactive: false,
        width: double.infinity,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.radar_rounded, size: 17, color: colors.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Radar SIATA en vivo',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                if (_loading)
                  SizedBox.square(
                    dimension: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$area · $weatherLine',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                color: colors.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              _ambient?.observationTime.isNotEmpty == true
                  ? '$coords · Observado ${_ambient!.observationTime}'
                  : coords,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _loading ? null : _loadRealData,
                    icon: Icon(CupertinoIcons.location, size: 13, color: colors.onSurface),
                    label: const Text('Actualizar GPS', maxLines: 1, overflow: TextOverflow.ellipsis),
                    style: neutralButtonStyle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => NanoSiataRadarSheet.show(context),
                    icon: Icon(Icons.map_outlined, size: 14, color: colors.onSurface),
                    label: const Text('Mapa del clima', maxLines: 1, overflow: TextOverflow.ellipsis),
                    style: neutralButtonStyle,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
