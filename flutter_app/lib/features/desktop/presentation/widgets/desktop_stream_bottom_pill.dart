// desktop_stream_bottom_pill.dart — Botón píldora Material 3 Expressive del dock VNC.
//
// QUÉ HACE: Renderiza una acción táctil del dock inferior del escritorio Linux,
//   adaptando su disposición entre modo vertical (icono sobre etiqueta) y modo
//   horizontal compacto (icono + etiqueta en fila).
// CÓMO FUNCIONA: Usa [Material] transparente + [InkWell] para ofrecer ripple
//   real de Material 3 Expressive, [HapticFeedback] ligero al pulsar y verifica
//   [Overlay.maybeOf] antes de envolver en [Tooltip] para evitar crashes.
// POR QUÉ EXISTE: Corrige el aplastamiento de texto en horizontal, elimina
//   cajas rojas "No Overlay" y separa la presentación de cada ítem (SRP - SOLID).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_models.dart';

/// Píldora interactiva del dock inferior con soporte Material 3 Expressive.
class DesktopStreamBottomPill extends StatelessWidget {
  final DesktopDockAction action;
  final Color accent;
  final bool compact;

  const DesktopStreamBottomPill({
    super.key,
    required this.action,
    required this.accent,
    required this.compact,
  });

  /// Construye el estilo tipográfico profesional heredando `Inter` del tema.
  TextStyle _labelStyle(BuildContext context, Color foreground) {
    final base = Theme.of(context).textTheme.labelSmall;
    return (base ?? const TextStyle(fontFamily: 'Inter')).copyWith(
      fontSize: compact ? 11.0 : 10.5,
      height: 1.1,
      letterSpacing: 0.1,
      fontWeight: action.selected ? FontWeight.w700 : FontWeight.w500,
      color: foreground,
    );
  }

  /// Ejecuta la acción real con respuesta háptica táctil discreta.
  void _handleTap() {
    HapticFeedback.selectionClick();
    action.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final selected = action.selected;
    final foreground = selected ? accent : Colors.white.withValues(alpha: 0.82);
    final background = selected
        ? accent.withValues(alpha: 0.22)
        : Colors.white.withValues(alpha: 0.06);
    final borderColor = selected
        ? accent.withValues(alpha: 0.78)
        : Colors.white.withValues(alpha: 0.12);
    final animDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final radius = BorderRadius.circular(compact ? 14 : 16);

    // En horizontal usa chip en fila (icono + texto) legible sin encoger fuente;
    // en vertical apila icono y etiqueta con ancho mínimo cómodo para el pulgar.
    final content = compact
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(action.icon, size: 16, color: foreground),
              const SizedBox(width: 5),
              Text(
                action.label,
                maxLines: 1,
                softWrap: false,
                style: _labelStyle(context, foreground),
              ),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(action.icon, size: 18, color: foreground),
              const SizedBox(height: 3),
              Text(
                action.label,
                maxLines: 1,
                softWrap: false,
                style: _labelStyle(context, foreground),
              ),
            ],
          );

    // [Material] garantiza un ancestro válido para [InkWell] (sin error visual).
    final pill = Semantics(
      button: true,
      selected: selected,
      label: action.label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: _handleTap,
          borderRadius: radius,
          splashColor: accent.withValues(alpha: 0.24),
          highlightColor: accent.withValues(alpha: 0.12),
          child: AnimatedContainer(
            duration: animDuration,
            curve: Curves.easeOutCubic,
            constraints: BoxConstraints(
              minWidth: compact ? 0 : 54,
              minHeight: compact ? 34 : 44,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 8,
              vertical: compact ? 6 : 5,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: radius,
              border: Border.all(
                color: borderColor,
                width: selected ? 1.1 : 0.8,
              ),
            ),
            child: content,
          ),
        ),
      ),
    );

    // Evita el error visual "No Overlay" (caja roja/amarilla) cuando el widget
    // se renderiza en un subárbol sin ancestro [Overlay].
    if (Overlay.maybeOf(context) == null) return pill;
    return Tooltip(message: action.label, child: pill);
  }
}
