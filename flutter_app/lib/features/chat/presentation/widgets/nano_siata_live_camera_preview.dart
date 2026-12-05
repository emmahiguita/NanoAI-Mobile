// nano_siata_live_camera_preview.dart — Vista M3 Expressive de ETA, consenso y cámara real SIATA.
// QUÉ HACE: Renderiza la píldora semántica de probabilidad/ETA, el sistema nuboso, viento dual,
//           consenso multi-base y fotografía instantánea (`Image.memory`) de la cámara cercana.
// CÓMO FUNCIONA: Reutiliza `NanoMotionDurations`/`NanoMotionCurves`, botones cápsula M3 Expressive
//                (`StadiumBorder`) y respeta `MediaQuery.disableAnimationsOf(context)`.
// POR QUÉ EXISTE: Aplica Material 3 Expressive sin blur extra manteniendo tarjetas < 200 líneas.
library;

import 'package:flutter/material.dart';
import 'package:nanoai/core/services/weather/rain_eta_models.dart';
import 'package:nanoai/core/services/weather/sky_photo_analyzer.dart';
import 'package:nanoai/core/theme/nano_motion.dart';

import 'nano_siata_camera_zoom_dialog.dart';

/// Bloque M3 Expressive de probabilidad, viento, consenso y fotografía en vivo de cámara SIATA.
class NanoSiataLiveCameraPreview extends StatelessWidget {
  const NanoSiataLiveCameraPreview({
    super.key,
    required this.eta,
    required this.cacheNonce,
    this.consensusSummary,
    this.probabilityLine,
    this.windCloudLine,
  });

  final RainEtaResult eta;
  final int cacheNonce;
  final String? consensusSummary;
  final String? probabilityLine;
  final String? windCloudLine;

  static ButtonStyle neutralButtonStyle(ColorScheme colors) => OutlinedButton.styleFrom(
    foregroundColor: colors.onSurface,
    backgroundColor: colors.onSurface.withValues(alpha: 0.06),
    side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.38)),
    shape: const StadiumBorder(),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    minimumSize: const Size(0, 36),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.compact,
    textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 11.5, fontWeight: FontWeight.w600),
  );

  static Color _toneFor(String? probLine, ColorScheme colors) {
    final up = (probLine ?? '').toUpperCase();
    if (up.contains('MUY ALTA')) return const Color(0xFFEF4444);
    if (up.contains('ALTA')) return const Color(0xFFF59E0B);
    if (up.contains('MODERADA')) return colors.primary;
    if (up.contains('BAJA')) return const Color(0xFF10B981);
    return colors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final cam = eta.liveCamera;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final tone = _toneFor(probabilityLine, colors);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: disableAnim ? Duration.zero : NanoMotionDurations.emphasized,
          curve: NanoMotionCurves.emphasized,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: tone.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tone.withValues(alpha: 0.55)),
          ),
          child: Text(
            probabilityLine != null ? '$probabilityLine · ${eta.summary}' : eta.summary,
            style: TextStyle(fontFamily: 'Inter', fontSize: 11.8, fontWeight: FontWeight.w700, color: colors.onSurface),
          ),
        ),
        if (windCloudLine != null && windCloudLine!.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            windCloudLine!,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'Inter', fontSize: 11.2, fontWeight: FontWeight.w500, color: colors.onSurface),
          ),
        ],
        if (consensusSummary != null && consensusSummary!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            consensusSummary!,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: colors.onSurface.withValues(alpha: 0.88)),
          ),
        ],
        if (cam != null) ...[
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                ColoredBox(
                  color: Colors.black,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 230, minHeight: 130),
                    child: InteractiveViewer(
                      minScale: 1.0,
                      maxScale: 16.0,
                      child: switch (SkyPhotoAnalyzer.cachedBytesFor(cam.url)) {
                        final bytes? => Image.memory(bytes, fit: BoxFit.contain, width: double.infinity, gaplessPlayback: true),
                        null => Image.network(
                          '${cam.url}?t=$cacheNonce',
                          fit: BoxFit.contain,
                          width: double.infinity,
                          gaplessPlayback: true,
                          loadingBuilder: (_, child, p) => p == null
                              ? child
                              : ColoredBox(color: colors.surfaceContainerHighest, child: const Center(child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)))),
                          errorBuilder: (_, __, ___) => ColoredBox(
                            color: colors.surfaceContainerHighest,
                            child: Center(child: Text('Cámara SIATA temporalmente no disponible', style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant))),
                          ),
                        ),
                      },
                    ),
                  ),
                ),
                Positioned(
                  top: 7, right: 7,
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => NanoSiataCameraZoomDialog.show(
                        context,
                        title: '${cam.name}${cam.barrio != null ? ' · ${cam.barrio}' : ''}',
                        subtitle: '${cam.lensLabel} · hace ${cam.ageMinutes} min',
                        imageUrl: cam.url,
                        cacheNonce: cacheNonce,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.zoom_in_rounded, size: 14, color: Colors.white),
                          SizedBox(width: 3),
                          Text('16×', style: TextStyle(fontFamily: 'Inter', fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
                        ]),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.74),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${cam.name}${cam.barrio != null ? ' · ${cam.barrio}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        Text(
                          '${cam.distanceKm != null ? 'a ${cam.distanceKm!.toStringAsFixed(1)} km${cam.bearingCardinal != null ? ' al ${cam.bearingCardinal}' : ''} · ' : ''}${cam.lensLabel} · hace ${cam.ageMinutes} min (foto 60 s SIATA)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 9.8, color: Color(0xFFE5E7EB)),
                        ),
                        if (cam.visualAnalysis != null)
                          Text(
                            cam.visualAnalysis!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontFamily: 'Inter', fontSize: 10, color: Color(0xFF7DD3FC)),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
