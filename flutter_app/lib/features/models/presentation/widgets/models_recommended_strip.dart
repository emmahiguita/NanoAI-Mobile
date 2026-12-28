/// Tira compacta de modelos recomendados según la RAM real del teléfono.
///
/// QUÉ HACE: muestra hasta 4 modelos de conversación ligeros y compatibles con este
/// dispositivo directamente en la vista `Explorar`, con acción de 1 toque (`Descargar` /
/// `Usar` / `Activo`) e insignia honesta (`Rápido` / `Ajustado`).
/// CÓMO FUNCIONA: lee `NanoDevicePerformanceTier`, prioriza `Gemma-3-1B-IT`, `Qwen3-0.6B`,
/// `Qwen2.5-1.5B` y `Qwen3-1.7B`, y reutiliza [UnifiedModelItem] y [ModelsNotifier].
/// POR QUÉ EXISTE: evita que el usuario navegue 5 capas y 34 modelos pesados para elegir
/// uno estable en poca RAM (< 145 líneas, sin pantallas ni listas duplicadas).
library;

import 'package:flutter/material.dart';

import '../../../../core/models/catalog_models.dart' show ModelKind;
import '../../../../core/performance/nano_device_performance_tier.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../application/models_notifier.dart';
import 'model_catalog_surface.dart';
import 'model_catalog_types.dart';

part 'models_recommended_card.part.dart';

class ModelsRecommendedStrip extends StatelessWidget {
  const ModelsRecommendedStrip({
    super.key,
    required this.items,
    required this.chatModel,
    required this.notifier,
    required this.onShowDetails,
  });

  final List<UnifiedModelItem> items;
  final String chatModel;
  final ModelsNotifier notifier;
  final ValueChanged<UnifiedModelItem> onShowDetails;

  static const _preferredOrder = <String>[
    'Gemma-3-1B-IT (GGUF Q4_K_M)',
    'Qwen3-0.6B-Instruct (LiteRT)',
    'Qwen2.5-1.5B-Instruct (GGUF Q4_0)',
    'Qwen3-1.7B (GGUF Q4_K_M)',
    'Qwen2.5-0.5B-Instruct (GGUF Q4_0)',
  ];

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final tier = NanoDevicePerformanceTier.instance;
    final maxRamGb = tier.isExtremeLowRam
        ? 1.0
        : (tier.isLowRam ? 1.5 : 2.2);

    final picked = _selectRecommended(items, maxRamGb);
    if (picked.isEmpty) return const SizedBox.shrink();

    final tierLabel = tier.isExtremeLowRam
        ? 'Ultra ligero'
        : (tier.isLowRam ? 'Poca RAM' : 'Apto para tu equipo');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Recomendados · $tierLabel',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ),
              Text(
                '≤ ${maxRamGb.toStringAsFixed(1)} GB RAM',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: picked.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) => _RecommendedCard(
              item: picked[index],
              isActive: chatModel.isNotEmpty && chatModel == picked[index].name,
              maxRamGb: maxRamGb,
              onTap: () => onShowDetails(picked[index]),
              onAction: () {
                final m = picked[index].catalog;
                if (m == null) return;
                if (m.installed) {
                  notifier.loadModel(m.id);
                } else if (m.isDownloading) {
                  notifier.cancelDownload();
                } else {
                  notifier.downloadModel(m.id);
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  static List<UnifiedModelItem> _selectRecommended(
    List<UnifiedModelItem> all,
    double maxRamGb,
  ) {
    final eligible = all
        .where(
          (it) =>
              it.isCatalog &&
              it.catalog!.kind == ModelKind.llm &&
              it.ramGb > 0 &&
              it.ramGb <= maxRamGb,
        )
        .toList();
    eligible.sort((a, b) {
      if (a.installed != b.installed) return a.installed ? -1 : 1;
      final ia = _preferredOrder.indexOf(a.name);
      final ib = _preferredOrder.indexOf(b.name);
      if (ia != ib) {
        if (ia == -1) return 1;
        if (ib == -1) return -1;
        return ia.compareTo(ib);
      }
      return a.ramGb.compareTo(b.ramGb);
    });
    return eligible.take(4).toList();
  }
}
