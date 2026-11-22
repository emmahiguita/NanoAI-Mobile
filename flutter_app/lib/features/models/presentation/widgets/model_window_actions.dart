// model_window_actions.dart — Acciones del modelo con favoritos visibles y disponibilidad real.
// CÓMO: oculta callbacks ausentes y delega el estado primario al botón común.
// POR QUÉ: evita ofrecer carga conversacional a OCR, voz o embeddings sin motor (< 130 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../../../core/theme/nano_motion_expressions.dart';
import 'model_card_action_button.dart';
import 'model_catalog_types.dart';
import 'nano_needle_sandbox_sheet.dart';

class ModelWindowActions extends StatefulWidget {
  const ModelWindowActions({
    super.key,
    required this.item,
    required this.active,
    required this.isFavorite,
    this.onUse,
    this.onDownload,
    this.onCancel,
    this.onUnload,
    this.onDelete,
    this.onToggleFavorite,
    this.onCompare,
    this.onShare,
  });
  final UnifiedModelItem item;
  final bool active, isFavorite;
  final VoidCallback? onUse, onDownload, onCancel, onUnload, onDelete;
  final VoidCallback? onToggleFavorite, onCompare, onShare;
  @override
  State<ModelWindowActions> createState() => _ModelWindowActionsState();
}

class _ModelWindowActionsState extends State<ModelWindowActions> {
  late bool _favorite = widget.isFavorite;
  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final status = item.isDownloading
        ? ModelUiStatus.downloading
        : item.installed && !item.runtimeReady
        ? ModelUiStatus.runtimeUnavailable
        : widget.active
        ? ModelUiStatus.active
        : item.installed
        ? ModelUiStatus.installed
        : ModelUiStatus.available;
    final isNeedle = item.name.toLowerCase().contains('needle');
    final scheme = Theme.of(context).colorScheme;

    return Wrap(
      spacing: 4,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ModelCardActionButton(
          status: status,
          isActive: widget.active,
          isLoading: item.catalog?.loading ?? false,
          sizeGb: item.sizeGb,
          onUse: item.runtimeReady ? widget.onUse : null,
          onDownload: widget.onDownload,
          onCancel: widget.onCancel,
          onUnload: widget.onUnload,
        ),
        if (isNeedle)
          TextButton.icon(
            icon: const Icon(Icons.science_rounded, size: 16),
            label: const Text('Abrir Sandbox'),
            onPressed: () => NanoNeedleSandboxSheet.show(context),
            style: TextButton.styleFrom(
              foregroundColor: scheme.primary,
              backgroundColor: scheme.primary.withValues(alpha: 0.12),
              minimumSize: const Size(48, 40),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        if (widget.onToggleFavorite != null)
          IconButton(
            tooltip: _favorite ? 'Quitar de favoritos' : 'Guardar en favoritos',
            isSelected: _favorite,
            color: _favorite ? const Color(0xFFEF4444) : scheme.onSurface,
            icon: NanoStateFadeIcon(
              stateId: _favorite,
              icon: _favorite ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
              color: _favorite ? const Color(0xFFEF4444) : scheme.onSurface,
            ),
            onPressed: () {
              widget.onToggleFavorite!();
              setState(() => _favorite = !_favorite);
            },
          ),
        if (widget.onCompare != null &&
            item.runtimeReady &&
            !item.isSpecialized)
          IconButton(
            icon: const Icon(NanoIcons.speed),
            tooltip: 'Comparar motores de texto',
            onPressed: widget.onCompare,
          ),
        if (widget.onShare != null)
          IconButton(
            icon: const Icon(NanoIcons.share),
            tooltip: 'Compartir ficha',
            onPressed: widget.onShare,
          ),
        if (widget.onDelete != null && item.installed)
          IconButton(
            icon: const Icon(NanoIcons.delete),
            tooltip: 'Eliminar archivo',
            color: scheme.error,
            onPressed: widget.onDelete,
          ),
      ],
    );
  }
}
