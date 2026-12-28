// payment_method_card.dart
//
// QUÉ HACE: presenta un método de pago y sus campos editables.
// CÓMO: expande los campos solo cuando el dueño activa el método.
// POR QUÉ: centraliza el estilo y evita duplicación en la vista guiada.

import 'package:flutter/material.dart';
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';

class PaymentMethodCard extends StatelessWidget {
  const PaymentMethodCard({
    super.key,
    required this.visual,
    required this.title,
    required this.icon,
    required this.enabled,
    required this.onToggle,
    required this.fields,
  });

  final AutomationVisualPalette visual;
  final String title;
  final IconData icon;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final List<Widget> fields;

  @override
  /// Presenta el estado sin contorno decorativo y mantiene el contenido adaptable.
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: visual.isDark
            ? Colors.white.withValues(alpha: 0.03)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: visual.outline.withValues(alpha: 0.18)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: enabled ? visual.accent : visual.textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: visual.text,
                  ),
                ),
              ),
              Switch(
                value: enabled,
                onChanged: onToggle,
                thumbColor: paymentSwitchThumbColor(visual),
                trackColor: paymentSwitchTrackColor(visual),
              ),
            ],
          ),
          if (enabled) ...[
            const Divider(height: 8),
            const SizedBox(height: 4),
            ...fields,
          ],
        ],
      ),
    );
  }
}

class PaymentMethodField extends StatelessWidget {
  const PaymentMethodField(
    this.visual,
    this.label,
    this.initialValue,
    this.onChanged, {
    super.key,
    this.hint = '',
  });

  final AutomationVisualPalette visual;
  final String label;
  final String initialValue;
  final ValueChanged<String> onChanged;
  final String hint;

  @override
  /// Edita el dato del método con etiqueta superior clara y alto contraste de lectura.
  Widget build(BuildContext context) {
    final fillColor = visual.isDark
        ? const Color(0xFF1E293B)
        : Colors.white;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: visual.text,
            ),
          ),
          const SizedBox(height: 4),
          TextFormField(
            initialValue: initialValue,
            onChanged: onChanged,
            cursorColor: visual.accent,
            style: TextStyle(
              color: visual.text,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                fontSize: 13,
                color: visual.textMuted.withValues(alpha: 0.55),
              ),
              filled: true,
              fillColor: fillColor,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              enabledBorder: _fieldBorder(
                visual.outline.withValues(alpha: 0.55),
              ),
              focusedBorder: _fieldBorder(visual.accent, width: 1.5),
              border: _fieldBorder(visual.outline.withValues(alpha: 0.55)),
            ),
          ),
        ],
      ),
    );
  }

  /// Mantiene el radio del campo y diferencia el foco mediante un borde neutro.
  OutlineInputBorder _fieldBorder(Color color, {double width = 0.8}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color, width: width),
      );
}

/// Comparte un indicador contrastado; el tema global no puede igualarlo a la pista.
WidgetStateProperty<Color?> paymentSwitchThumbColor(
  AutomationVisualPalette visual,
) => WidgetStateProperty.resolveWith(
  (states) => states.contains(WidgetState.selected)
      ? visual.onAccent
      : visual.textMuted,
);

/// Comparte la pista de pagos sin depender de colores globales de interruptores.
WidgetStateProperty<Color?> paymentSwitchTrackColor(
  AutomationVisualPalette visual,
) => WidgetStateProperty.resolveWith(
  (states) => states.contains(WidgetState.selected)
      ? visual.accent
      : visual.outline.withValues(alpha: 0.18),
);
