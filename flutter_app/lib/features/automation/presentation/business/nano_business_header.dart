import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/nano_business_icon.dart';
import '../automation_visual_theme.dart';

/// Cabecera única para teléfono, tableta, modo horizontal y texto ampliado.
class NanoBusinessHeader extends StatelessWidget {
  const NanoBusinessHeader({super.key, required this.businessName});

  final String businessName;

  /// Mantiene la navegación y la identidad sin duplicar controles de Canales.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final name = businessName.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          BackButton(
            onPressed: () async {
              final popped = await Navigator.of(context).maybePop();
              if (!popped && context.mounted) context.go('/automation');
            },
          ),
          const NanoBusinessIcon(size: 34, isTile: true),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nano Negocio',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: visual.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (name.isNotEmpty)
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: visual.textMuted),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Campañas y promociones',
            onPressed: () => context.push('/promotions'),
            icon: Icon(
              Icons.campaign_outlined,
              color: visual.text,
              size: 21,
            ),
          ),
        ],
      ),
    );
  }
}
