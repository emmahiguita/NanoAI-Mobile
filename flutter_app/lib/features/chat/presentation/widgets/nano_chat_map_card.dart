// nano_chat_map_card.dart — Tarjeta interactiva profesional de mapas y ubicaciones en el Chat.
// QUÉ HACE: Presenta coordenadas, direcciones o enlaces geográficos detectados en una respuesta
//           del asistente con acceso inmediato a Mapa Modal, Ventana Flotante (PiP) y Maps externo.
// CÓMO FUNCIONA: Reutiliza GlassSurface, NanoSiataRadarSheet, NanoSiataFloatingOverlay y url_launcher.
// POR QUÉ: Permite invocar mapas de forma profesional y monocromática para cualquier lugar (< 199 líneas).
library;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import 'package:nanoai/core/widgets/live_animations.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/nano_map_target.dart';
import 'nano_siata_floating_window.dart';
import 'nano_siata_radar_sheet.dart';

/// Tarjeta contextual de mapa para ubicaciones, rutas y coordenadas en el Chat.
class NanoChatMapCard extends StatelessWidget {
  const NanoChatMapCard({super.key, required this.target});

  final NanoMapTarget target;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final subtitle = target.hasCoordinates
        ? '${target.latitude!.toStringAsFixed(4)}, ${target.longitude!.toStringAsFixed(4)} · Mapa interactivo'
        : 'Explorar ubicación, capas y telemetría en vivo';

    final buttonStyle = OutlinedButton.styleFrom(
      foregroundColor: scheme.onSurface,
      backgroundColor: scheme.onSurface.withValues(alpha: 0.05),
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
      label: 'Tarjeta de mapa interactivo para ${target.label}',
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
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: scheme.onSurface.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(
                    target.isWeatherMode
                        ? Icons.radar_rounded
                        : CupertinoIcons.map_pin_ellipse,
                    size: 16,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        target.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                PressableScale(
                  child: OutlinedButton.icon(
                    style: buttonStyle,
                    icon: Icon(
                      target.isWeatherMode
                          ? Icons.radar_rounded
                          : Icons.map_outlined,
                      size: 14,
                    ),
                    label: Text(
                      target.isWeatherMode ? 'Abrir radar' : 'Abrir mapa',
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      NanoSiataRadarSheet.show(context, target: target);
                    },
                  ),
                ),
                PressableScale(
                  child: OutlinedButton.icon(
                    style: buttonStyle,
                    icon: const Icon(
                      Icons.picture_in_picture_alt_rounded,
                      size: 14,
                    ),
                    label: const Text('Flotante'),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      NanoSiataFloatingOverlay.show(context, target: target);
                    },
                  ),
                ),
                PressableScale(
                  child: OutlinedButton.icon(
                    style: buttonStyle,
                    icon: const Icon(Icons.open_in_new_rounded, size: 13),
                    label: const Text('Maps'),
                    onPressed: () async {
                      HapticFeedback.selectionClick();
                      await launchUrl(
                        target.externalMapsUri(),
                        mode: LaunchMode.externalApplication,
                      );
                    },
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
