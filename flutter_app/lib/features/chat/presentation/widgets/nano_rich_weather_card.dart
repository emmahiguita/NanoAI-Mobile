import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'package:nanoai/core/widgets/nano_components.dart';
import '../../../../core/services/ambient_context_service.dart';
import '../../domain/nano_map_target.dart';
import 'nano_siata_radar_sheet.dart';

part 'nano_rich_weather_data.part.dart';

/// Resumen meteorológico compacto y sobrio, construido solo con datos reales
/// verificados y con acceso limpio al mapa meteorológico de la ubicación actual.
class NanoRichWeatherCard extends StatelessWidget {
  const NanoRichWeatherCard({super.key, required this.data});

  final NanoWeatherData data;

  /// Extrae las métricas y, en Windows, el punto documentado en el mismo mensaje.
  static NanoWeatherData? parse(String text) => _parseWeatherCard(text);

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
                onTap: () =>
                    NanoSiataRadarSheet.show(context, target: data.mapTarget),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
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
                      Icon(
                        Icons.map_outlined,
                        size: 12,
                        color: colors.onSurface,
                      ),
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
            Divider(
              height: 1,
              color: colors.outlineVariant.withValues(alpha: 0.3),
            ),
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
      parts.add(
        '${data.isModeled ? 'Modelo Open-Meteo' : 'Observación'} ${data.observedAt}',
      );
    }
    if (data.consultedAt case final value?) {
      final hour = value.hour.toString().padLeft(2, '0');
      final minute = value.minute.toString().padLeft(2, '0');
      parts.add('consultado $hour:$minute');
    }
    return parts.join(' · ');
  }
}
