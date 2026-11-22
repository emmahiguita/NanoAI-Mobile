// model_card_action_button.dart — Acciones del catálogo de modelos con profundidad 3D de relleno.
// QUÉ HACE: Renderiza el botón de acción de cada modelo (Activo, Cargar, Descargar, Cancelar).
// CÓMO FUNCIONA: Envuelve la acción en [NanoLiquidButtonSurface] (`filled: true` para estados
//   activos o listos para cargar, `filled: false` para descarga/neutro) con escala táctil.
// POR QUÉ: Unifica la profundidad 3D de relleno en Modelos con el resto de la app (< 150 líneas).
library;

import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../../../core/theme/nano_motion.dart';
import '../../../../core/theme/nano_motion_expressions.dart';
import '../../../../core/widgets/nano_liquid_button_surface.dart';
import 'model_screen_helpers.dart';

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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final nanoColors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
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
        ? ('Activo', NanoIcons.checkCircle, onUnload, 'Liberar modelo activo')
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
    final isPrimaryFill = isActive || status == ModelUiStatus.installed;
    final fg = isPrimaryFill
        ? NanoPaletteBrightness.buttonForeground(nanoColors.primary, isDark)
        : scheme.onSurface;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedSize(
      duration: reduced ? Duration.zero : NanoMotionDurations.standard,
      curve: NanoMotionCurves.emphasized,
      alignment: Alignment.centerRight,
      child: NanoListStateFade(
        stateKey: stateKey,
        child: NanoPressScale(
          onPressed: action,
          borderRadius: BorderRadius.circular(12),
          child: Tooltip(
            message: tooltip,
            child: NanoLiquidButtonSurface(
              colors: nanoColors,
              isDark: isDark,
              radius: 12,
              filled: isPrimaryFill,
              disabled: action == null,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: action,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        NanoStateFadeIcon(
                          stateId: stateKey,
                          icon: icon,
                          size: 15,
                          color: fg,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          label,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: fg,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
