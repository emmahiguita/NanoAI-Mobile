// QUÉ: acciones reales del catálogo con una presentación neutra Material.
// CÓMO: conserva la prioridad de estados y los callbacks de carga y descarga.
// POR QUÉ: comunica el estado mediante texto e iconos, no con colores competidores.
import 'package:flutter/material.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../../../core/theme/nano_motion.dart';
import '../../../../core/theme/nano_motion_expressions.dart';
import 'model_screen_helpers.dart';
import 'model_catalog_surface.dart';

class ModelCardActionButton extends StatelessWidget {
  final ModelUiStatus status;
  final bool isActive, isLoading;
  final double sizeGb;
  final VoidCallback? onUse, onDownload, onCancel, onUnload;
  const ModelCardActionButton({
    super.key,
    required this.status,
    required this.isActive,
    required this.isLoading,
    required this.sizeGb,
    this.onUse,
    this.onDownload,
    this.onCancel,
    this.onUnload,
  });

  // El indicador solo aparece durante una carga real; no anima tarjetas inactivas.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final stateKey = isLoading ? 'loading' : '${status.name}:$isActive';
    if (isLoading) {
      return NanoListStateFade(
        stateKey: stateKey,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    // Activo conserva su acción de liberar memoria; solo cambia su presentación.
    final (
      label,
      icon,
      action,
      tooltip,
    ) = status == ModelUiStatus.runtimeUnavailable
        ? (
            'No disponible',
            NanoIcons.info,
            null,
            'Esta función todavía no tiene un adaptador conectado en Nano',
          )
        : isActive
        ? (
            'Activo',
            NanoIcons.checkCircle,
            onUnload,
            'Liberar modelo activo',
          )
        : status == ModelUiStatus.installed
        ? ('Cargar', NanoIcons.play, onUse, 'Cargar modelo')
        : status == ModelUiStatus.downloading
        ? ('Cancelar', NanoIcons.close, onCancel, 'Cancelar descarga')
        : (
            '${sizeGb.toStringAsFixed(1)} GB',
            NanoIcons.download,
            onDownload,
            'Descargar modelo',
          );
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedSize(
      duration: reduced ? Duration.zero : NanoMotionDurations.standard,
      curve: NanoMotionCurves.emphasized,
      alignment: Alignment.centerRight,
      child: NanoListStateFade(
        stateKey: stateKey,
        child: NanoPressScale(
          onPressed: action,
          borderRadius: BorderRadius.circular(10),
          child: Tooltip(
            message: tooltip,
            child: TextButton.icon(
              onPressed: action,
              icon: NanoStateFadeIcon(stateId: stateKey, icon: icon, size: 16),
              label: Text(label),
              style: TextButton.styleFrom(
                foregroundColor: isActive
                    ? colors.onPrimaryContainer
                    : colors.onSurface,
                backgroundColor: isActive
                    ? colors.primaryContainer
                    : modelCatalogSurface(context),
                minimumSize: const Size(48, 40),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                textStyle: Theme.of(context).textTheme.labelMedium,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
