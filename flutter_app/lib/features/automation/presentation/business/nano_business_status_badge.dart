import 'package:flutter/material.dart';

/// Un solo control para la regla comercial; evita capsula, indicador y switch duplicados.
class NanoBusinessStatusBadge extends StatelessWidget {
  const NanoBusinessStatusBadge({
    super.key,
    required this.isActive,
    this.onChanged,
    this.compact = false,
  });
  final bool isActive, compact;
  final ValueChanged<bool>? onChanged;

  /// Conserva el callback de la regla, sin afirmar permisos ni entrega de mensajes.
  @override
  Widget build(BuildContext context) {
    if (compact) {
      return IconButton(
        tooltip: isActive ? 'Regla activa: pausar' : 'Regla pausada: activar',
        onPressed: onChanged == null ? null : () => onChanged!(!isActive),
        icon: Icon(
          isActive ? Icons.check_circle_outline : Icons.pause_circle_outline,
        ),
      );
    }
    return Semantics(
      toggled: isActive,
      child: TextButton.icon(
        onPressed: onChanged == null ? null : () => onChanged!(!isActive),
        icon: Icon(
          isActive ? Icons.check_circle_outline : Icons.pause_circle_outline,
          size: 18,
        ),
        label: Text(isActive ? 'Regla activa' : 'Regla pausada'),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
      ),
    );
  }
}
