// QUÉ: ficha compacta de formato, almacenamiento y estado del archivo.
// CÓMO: Wrap deja que cada dato ocupe su altura sin forzar una fila horizontal.
// POR QUÉ: la ficha también se abre en horizontal y con texto ampliado.
import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import 'model_catalog_types.dart';

class ModelWindowFacts extends StatelessWidget {
  const ModelWindowFacts({super.key, required this.item});
  final UnifiedModelItem item;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = NanoThemeExtension.of(context).colors;
    final facts = <String, String>{
      'Motor': item.backendLabel,
      'Tamaño': '${item.sizeGb.toStringAsFixed(2)} GB',
      if (item.ramGb > 0)
        'RAM estimada': '≈ ${item.ramGb.toStringAsFixed(1)} GB',
      'Estado': item.installed ? 'Instalado' : 'Sin instalar',
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Wrap(
        spacing: 20,
        runSpacing: 12,
        children: [
          for (final fact in facts.entries)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  fact.key,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  fact.value,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
