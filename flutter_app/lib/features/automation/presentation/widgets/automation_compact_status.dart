import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_type.dart';
import '../../domain/automation_result.dart';
import 'automation_history_panel.dart';

/// Actividad compacta y universal de Nano.
///
/// La pantalla principal solo presenta el resultado humano. La evidencia del
/// motor permanece disponible bajo demanda para no convertir Inicio en un log.
class AutomationCompactStatus extends StatelessWidget {
  const AutomationCompactStatus({
    super.key,
    required this.goal,
    required this.running,
    required this.status,
    required this.reason,
    this.onConfirm,
  });
  final String goal, reason;
  final bool running;
  final AutomationResultStatus? status;
  final VoidCallback? onConfirm;

  String get _label => running
      ? 'Trabajando en el dispositivo…'
      : switch (status) {
          AutomationResultStatus.completed => 'Completado',
          AutomationResultStatus.completedUnverified => 'Entrega sin confirmar',
          AutomationResultStatus.paused => 'Requiere confirmación',
          AutomationResultStatus.cancelled => 'Cancelado',
          AutomationResultStatus.outcomeUnknown => 'Resultado incierto',
          AutomationResultStatus.denied => 'Acción no autorizada',
          _ => 'No completado',
        };

  String get _title {
    if (running) return goal;
    if (status == AutomationResultStatus.completed) {
      final openMatch = RegExp(
        r'^abre\s+(.+?)[.!]?$',
        caseSensitive: false,
      ).firstMatch(goal.trim());
      if (openMatch != null) {
        final target = openMatch.group(1)!.trim();
        return '$target abierto';
      }
      return 'Tarea completada';
    }
    return switch (status) {
      AutomationResultStatus.completedUnverified => 'Revisa el resultado',
      AutomationResultStatus.paused => 'Nano necesita tu confirmación',
      AutomationResultStatus.denied => 'Acción no autorizada',
      AutomationResultStatus.noPlan => 'Nano necesita más información',
      AutomationResultStatus.failed => 'No se pudo completar',
      AutomationResultStatus.outcomeUnknown => 'Revisa la aplicación',
      AutomationResultStatus.cancelled => 'Tarea cancelada',
      _ => goal,
    };
  }

  ({IconData icon, Color color}) _presentation(NanoColors colors) {
    if (running) {
      return (icon: Icons.auto_awesome_rounded, color: colors.accent);
    }
    return switch (status) {
      AutomationResultStatus.completed => (
        icon: Icons.check_rounded,
        color: colors.success,
      ),
      AutomationResultStatus.completedUnverified ||
      AutomationResultStatus.paused ||
      AutomationResultStatus.denied ||
      AutomationResultStatus.noPlan ||
      AutomationResultStatus.outcomeUnknown => (
        icon: Icons.info_outline_rounded,
        color: colors.warning,
      ),
      AutomationResultStatus.failed => (
        icon: Icons.close_rounded,
        color: colors.error,
      ),
      AutomationResultStatus.cancelled ||
      null => (icon: Icons.remove_rounded, color: colors.onSurfaceVariant),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final visual = _presentation(colors);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      container: true,
      liveRegion: true,
      label: '$_title. $_label',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 32,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: visual.color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: running && !disableAnimations
                      ? SizedBox.square(
                          dimension: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: visual.color,
                          ),
                        )
                      : Icon(visual.icon, size: 18, color: visual.color),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NanoType.label(
                      colors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NanoType.caption(visual.color),
                  ),
                ],
              ),
            ),
            if (!running) ...[
              const SizedBox(width: 6),
              if (status == AutomationResultStatus.paused && onConfirm != null)
                TextButton(
                  onPressed: onConfirm,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Confirmar'),
                ),
              // Reutiliza el mismo panel limpio de "Historial de acciones" para evitar
              // vistas duplicadas o popovers redondeados separados.
              TextButton(
                onPressed: () => showAutomationHistory(context),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Ver actividad'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
