// atmosphere_radar_runner.dart — Ejecutor real del nowcast semi-Lagrangiano sobre SIATA.
//
// QUÉ HACE: Conecta `SiataRadarStatus.frames` (WebP reales descargados por `SiataReflectivityFeed`)
// con `SiataAtmosphereAdapter` y `AtmosphereNowcastEngine` para calcular movimiento observado
// (píxeles/cuadro, rumbo cardinal, confianza y tendencia de cobertura).
// CÓMO FUNCIONA: Cuando existen `>= 2` barridos distintos y decodificables, estima el campo
// de desplazamiento SAD 3x3 mediana y extrapola 3 pasos futuros conservando masa.
// POR QUÉ EXISTE: Activa en producción el motor físico puro-Dart de `atmospheric/` en lugar de
// dejarlo huérfano, respetando el límite honesto de intensidad relativa (sin paleta dBZ oficial).
library;

import 'dart:math' as math;

import '../siata_live_models.dart';
import 'atmosphere_grid.dart';
import 'atmosphere_metrics.dart';
import 'atmosphere_nowcast.dart';
import 'siata_atmosphere_adapter.dart';

/// Resumen observable del movimiento atmosférico estimado sobre barridos radar SIATA reales.
class RadarMotionSummary {
  const RadarMotionSummary({
    required this.frameCount,
    required this.speedPxPerFrame,
    required this.toBearingDeg,
    required this.toCardinal,
    required this.confidence,
    required this.currentCoveragePct,
    required this.projectedCoveragePct,
    required this.coverageTrend,
  });

  final int frameCount;
  final double speedPxPerFrame;
  final double toBearingDeg;
  final String toCardinal;
  final double confidence;
  final double currentCoveragePct;
  final double projectedCoveragePct;

  /// `'expanding'`, `'decaying'` o `'steady'` según el cambio de cobertura proyectada.
  final String coverageTrend;

  /// Serialización compacta para `SiataSnapshot.toWebPayload()` y auditoría.
  Map<String, dynamic> toJson() => {
        'frameCount': frameCount,
        'speedPxPerFrame': speedPxPerFrame,
        'toBearingDeg': toBearingDeg,
        'toCardinal': toCardinal,
        'confidence': confidence,
        'currentCoveragePct': currentCoveragePct,
        'projectedCoveragePct': projectedCoveragePct,
        'coverageTrend': coverageTrend,
        'calibratedDbz': false,
      };
}

/// Puente ligero entre barridos SIATA (`SiataRadarStatus`) y el motor `AtmosphereNowcastEngine`.
abstract final class AtmosphereRadarRunner {
  static const double _relativeThreshold = 0.15;
  static const _engine = AtmosphereNowcastEngine();

  /// Calcula el movimiento y tendencia sobre los últimos cuadros reales (`null` si `< 2` cuadros).
  static Future<RadarMotionSummary?> analyzeStatus(
    SiataRadarStatus? status, {
    int targetWidth = 64,
    int steps = 3,
  }) async {
    if (status == null || status.frames.length < 2) return null;
    final grids = await SiataAtmosphereAdapter.fromFrames(
      status.frames,
      targetWidth: targetWidth,
      maxFrames: 4,
    );
    if (grids.length < 2) return null;
    return analyzeGrids(grids, steps: steps);
  }

  /// Ejecuta el nowcast determinista directamente sobre mallas en memoria (apto para pruebas).
  static RadarMotionSummary analyzeGrids(
    List<AtmosphereGrid> grids, {
    int steps = 3,
    double threshold = _relativeThreshold,
  }) {
    final nowcast = _engine.run(
      history: grids,
      config: AtmosphereNowcastConfig(
        steps: steps,
        threshold: threshold,
        conserveMass: true,
      ),
    );
    final current = grids.last;
    final uMean = nowcast.motion.meanU;
    final vMean = nowcast.motion.meanV;
    final speed = math.sqrt(uMean * uMean + vMean * vMean);
    // En pantalla +x es Este y +y es Sur; convertimos a rumbo geográfico (0° = Norte, 90° = Este).
    final brg = speed < 1e-6
        ? 0.0
        : (math.atan2(uMean, -vMean) * 180.0 / math.pi + 360.0) % 360.0;
    final currCov = current.fractionAbove(threshold) * 100.0;
    final projCov = nowcast.finalCoverage * 100.0;
    final delta = projCov - currCov;
    final trend = delta > 0.5 ? 'expanding' : (delta < -0.5 ? 'decaying' : 'steady');
    return RadarMotionSummary(
      frameCount: grids.length,
      speedPxPerFrame: double.parse(speed.toStringAsFixed(2)),
      toBearingDeg: double.parse(brg.toStringAsFixed(1)),
      toCardinal: _cardinal(brg),
      confidence: double.parse(nowcast.motion.confidence.toStringAsFixed(2)),
      currentCoveragePct: double.parse(currCov.toStringAsFixed(1)),
      projectedCoveragePct: double.parse(projCov.toStringAsFixed(1)),
      coverageTrend: trend,
    );
  }

  /// Calcula skill (IoU/CSI/FSS/MAE) entre un nowcast y la malla observada real posterior.
  static Map<String, double> evaluateAgainst(
    AtmosphereGrid forecast,
    AtmosphereGrid observed, {
    double threshold = _relativeThreshold,
  }) {
    final table = AtmosphereSkill.contingency(forecast, observed, threshold);
    return {
      'pod': table.pod,
      'far': table.far,
      'csi': table.csi,
      'iou': AtmosphereSkill.iou(forecast, observed, threshold),
      'fss': AtmosphereSkill.fss(forecast, observed, threshold),
      'mae': AtmosphereSkill.mae(forecast, observed),
      'rmse': AtmosphereSkill.rmse(forecast, observed),
    };
  }

  static String _cardinal(double deg) => const [
        'Norte',
        'Noreste',
        'Oriente',
        'Sureste',
        'Sur',
        'Suroeste',
        'Occidente',
        'Noroeste',
      ][(deg / 45.0).round() % 8];
}
