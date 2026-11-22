// QUÉ HACE: Muestra métricas de rendimiento previo o ausencia de medición en el equipo.
// CÓMO FUNCIONA: Consulta el registro local por el nombre exacto del modelo con alto contraste.
// POR QUÉ: Mantiene legibilidad y estética limpia dentro de la ficha flotante.
library;

import 'package:flutter/cupertino.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../domain/mobile_hardware_benchmark.dart';

class ModelDeviceEvidenceCard extends StatelessWidget {
  final String modelName;

  const ModelDeviceEvidenceCard({super.key, required this.modelName});

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final benchmark = MobileHardwareBenchmarkRegistry.findForModel(modelName);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(NanoRadius.medium),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            benchmark == null
                ? CupertinoIcons.info
                : CupertinoIcons.speedometer,
            size: 17,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  benchmark == null
                      ? 'Sin medición en este equipo'
                      : 'Prueba previa · ${benchmark.phoneTested}',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                if (benchmark != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${benchmark.soc} · ≈${benchmark.tokensPerSec.toStringAsFixed(2)} tok/s · ${benchmark.ttftSeconds.toStringAsFixed(1)} s inicio',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: colors.onSurface.withValues(alpha: 0.82),
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  benchmark == null
                      ? 'La velocidad aún no se ha medido en este dispositivo.'
                      : 'Rendimiento estimado según una ejecución previa.',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
