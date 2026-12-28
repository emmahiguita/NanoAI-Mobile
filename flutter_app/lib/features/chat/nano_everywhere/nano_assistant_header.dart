import 'package:flutter/material.dart';
import 'nano_ai_models.dart';

/// Cabecera minimalista y limpia de Búho AI (sin ilustración de búho ni timers).
///
/// - QUÉ HACE: Muestra el título, el estado real de actividad y los controles de
///   historial, minimizar y cerrar.
/// - CÓMO FUNCIONA: Tocar el título ejecuta [onExpand] para abrir el módulo principal.
/// - POR QUÉ: Mantiene el panel 100% limpio, legible y sin decodificar imágenes extra.
class NanoAssistantHeader extends StatelessWidget {
  const NanoAssistantHeader({
    super.key,
    required this.onClose,
    required this.onHistory,
    this.onExpand,
    this.onMinimize,
    this.compact = false,
    this.activity = NanoActivity.idle,
  });

  final VoidCallback onClose;
  final VoidCallback? onHistory;
  final VoidCallback? onExpand;
  final VoidCallback? onMinimize;
  final bool compact;
  final NanoActivity activity;

  /// Subtítulo vivo acorde al estado del controlador (sin promesas falsas).
  String _activitySubtitle() => switch (activity) {
    NanoActivity.listening => 'Escuchando…',
    NanoActivity.thinking ||
    NanoActivity.debating ||
    NanoActivity.comparing => 'Pensando…',
    NanoActivity.acting => 'Ejecutando acción…',
    NanoActivity.success => 'Listo',
    NanoActivity.error => 'Revisar aviso',
    _ => 'Asistente de Nano',
  };

  /// Color semántico discreto del indicador de actividad (sin neón).
  Color? _statusDotColor(ColorScheme colors) => switch (activity) {
    NanoActivity.listening ||
    NanoActivity.thinking ||
    NanoActivity.debating ||
    NanoActivity.comparing ||
    NanoActivity.acting => colors.primary,
    NanoActivity.error => colors.error,
    _ => null,
  };

  /// Construye la cabecera tipográfica limpia conservando la acción de expandir.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dotColor = _statusDotColor(colors);
    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: 'Abrir módulo de Nano',
            child: InkWell(
              onTap: onExpand,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: compact ? 2 : 4,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Búho AI',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: compact ? 14 : 15,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (dotColor != null) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            _activitySubtitle(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontSize: 11,
                                  color: dotColor ?? colors.onSurfaceVariant,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (onHistory != null)
          IconButton(
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            tooltip: 'Historial de acciones',
            onPressed: onHistory,
            icon: const Icon(Icons.history_rounded, size: 18),
            color: colors.onSurfaceVariant,
          ),
        IconButton(
          constraints: const BoxConstraints.tightFor(width: 34, height: 34),
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          tooltip: 'Minimizar panel',
          onPressed: onMinimize,
          icon: const Icon(Icons.remove_rounded, size: 18),
          color: colors.onSurfaceVariant,
        ),
        IconButton(
          constraints: const BoxConstraints.tightFor(width: 34, height: 34),
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          tooltip: 'Cerrar asistente',
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded, size: 18),
          color: colors.onSurfaceVariant,
        ),
      ],
    );
  }
}
