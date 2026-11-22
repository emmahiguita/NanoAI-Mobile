import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'package:nanoai/core/widgets/nano_components.dart';
import '../../../../core/services/ambient_context_service.dart';
import 'nano_siata_radar_sheet.dart';

part 'nano_rich_weather_data.part.dart';

/// Resumen meteorológico compacto y sobrio, construido solo con datos reales
/// verificados y con acceso limpio al mapa meteorológico de la ubicación actual.
class NanoRichWeatherCard extends StatelessWidget {
  const NanoRichWeatherCard({super.key, required this.data});

  final NanoWeatherData data;

  static NanoWeatherData? parse(String text) {
    final lower = text.toLowerCase();
    final isWeather =
        lower.contains('clima') ||
        lower.contains('temperatura') ||
        lower.contains('lluvia') ||
        lower.contains('humedad');
    if (!isWeather) return null;

    final temperature = RegExp(
      r'-?\d{1,2}(?:[\.,]\d+)?\s*°\s*[cC]',
    ).firstMatch(text)?.group(0)?.replaceAll(' ', '');
    final humidity = RegExp(
      r'\d{1,3}\s*%',
    ).firstMatch(text)?.group(0)?.replaceAll(' ', '');
    if (temperature == null || humidity == null) return null;

    final condition = lower.contains('tormenta')
        ? 'Tormenta'
        : lower.contains('lluvia')
        ? 'Lluvia'
        : lower.contains('nublado')
        ? 'Nublado'
        : 'Condiciones actuales';
    final live = AmbientContextService.instance.latestForUi;
    final resolvedLocation = live != null && !live.isEmpty
        ? (live.providerArea.isNotEmpty ? live.providerArea : live.location)
        : null;
    return NanoWeatherData(
      temperature: temperature,
      condition: condition,
      humidity: 'Humedad $humidity',
      location: resolvedLocation,
      observedAt: live?.observationTime,
      consultedAt: live?.lastUpdated,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GlassSurface(
      interactive: false,
      width: double.infinity,
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 13,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  data.location?.isNotEmpty == true
                      ? data.location!
                      : 'Ubicación consultada',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              InkWell(
                onTap: () => NanoSiataRadarSheet.show(context),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colors.onSurface.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.map_outlined, size: 12, color: colors.onSurface),
                      const SizedBox(width: 4),
                      Text(
                        'Mapa del clima',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const _AnimatedWeatherGlyph(),
              const SizedBox(width: 10),
              NanoMetricText(data.temperature),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      data.condition,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data.humidity,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (data.observedAt?.isNotEmpty == true ||
              data.consultedAt != null) ...[
            const SizedBox(height: 8),
            Divider(height: 1, color: colors.outlineVariant.withValues(alpha: 0.3)),
            const SizedBox(height: 7),
            Text(
              _timeLine(data),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 10.5,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _timeLine(NanoWeatherData data) {
    final parts = <String>[];
    if (data.observedAt?.isNotEmpty == true) {
      parts.add('Observación ${data.observedAt}');
    }
    if (data.consultedAt case final value?) {
      final hour = value.hour.toString().padLeft(2, '0');
      final minute = value.minute.toString().padLeft(2, '0');
      parts.add('consultado $hour:$minute');
    }
    return parts.join(' · ');
  }
}
