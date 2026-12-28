// model_perspective_card.dart — Tarjeta ligera del catálogo de modelos con transición Hero.
// QUÉ HACE: Renderiza la tarjeta con portada de marca a la izquierda, metadatos y acciones a la derecha.
// CÓMO FUNCIONA: StatelessWidget sin AnimationController ni flip 3D redundante; tocar abre ModelFloatingWindow.
// POR QUÉ: Elimina el costo de animación por tarjeta y unifica la iconografía (< 100 líneas).
library;

import 'package:flutter/material.dart';
import '../../../../core/performance/nano_device_performance_tier.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_icons.dart';
import 'model_3d_logo_box.dart';
import 'model_card_action_button.dart';
import 'model_catalog_types.dart';
import 'model_download_progress.dart';
import 'nano_needle_sandbox_sheet.dart';

part 'model_perspective_front.part.dart';

/// Tarjeta principal de un modelo en el catálogo o en listas filtradas.
class ModelPerspectiveCard extends StatelessWidget {
  final UnifiedModelItem item;
  final bool isActive, isLoading;
  final ModelUiStatus status;
  final VoidCallback onTapDetails;
  final VoidCallback? onUse, onDownload, onCancel, onUnload, onDelete;

  const ModelPerspectiveCard({
    super.key,
    required this.item,
    required this.isActive,
    required this.isLoading,
    required this.status,
    required this.onTapDetails,
    this.onUse,
    this.onDownload,
    this.onCancel,
    this.onUnload,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return _buildFront(context, colors);
  }
}

/// Etiqueta compacta para tipo/arquitectura del modelo en la tarjeta.
class ModelTagBadge extends StatelessWidget {
  final String label;
  final Color color;

  const ModelTagBadge({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: color,
        ),
      ),
    );
  }
}
