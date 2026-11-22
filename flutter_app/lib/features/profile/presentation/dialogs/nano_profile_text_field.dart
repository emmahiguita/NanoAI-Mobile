import 'package:flutter/material.dart';

import '../../../../core/theme/nano_icons.dart';

/// Campo de texto editorial limpio con botón de borrado `NanoIcons.close`.
///
/// - QUÉ HACE: Renderiza un `TextFormField` con tipografía `Inter`, ocultando el
///   contador numérico salvo en campos extensos donde [showCounter] es `true`.
/// - POR QUÉ: Evita ruido visual de 9 contadores simultáneos en formularios cortos
///   y unifica el botón de limpieza con la familia oficial `CupertinoIcons`.
class NanoProfileTextField extends StatelessWidget {
  const NanoProfileTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.onChanged,
    this.hint,
    this.prefix,
    this.maxLength = 80,
    this.maxLines = 1,
    this.showCounter = false,
    this.autofocus = false,
    this.keyboard,
    this.action = TextInputAction.next,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;
  final String? hint;
  final String? prefix;
  final int maxLength;
  final int maxLines;
  final bool showCounter;
  final bool autofocus;
  final TextInputType? keyboard;
  final TextInputAction action;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      maxLength: maxLength,
      maxLines: maxLines,
      autofocus: autofocus,
      keyboardType: keyboard,
      textInputAction: action,
      validator: validator,
      style: const TextStyle(fontFamily: 'Inter', fontSize: 14.5),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixText: prefix,
        counterText: showCounter ? null : '',
        border: const OutlineInputBorder(),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Limpiar',
                icon: const Icon(NanoIcons.close, size: 16),
                onPressed: () {
                  controller.clear();
                  onChanged();
                },
              ),
      ),
      onChanged: (_) => onChanged(),
    ),
  );
}
