part of 'nano_personal_phrase_dialog.dart';

/// Estilos y selector de tono utilizados por el editor existente.
extension _NanoPersonalPhraseDialogFields on _NanoPersonalPhraseDialogState {
  /// Incluye el tono guardado y usa el ancho de la tarjeta para texto ampliado.
  Widget _toneSelector(int i, AutomationVisualPalette visual) {
    final current = (_respTones.length > i && _respTones[i].trim().isNotEmpty)
        ? _respTones[i].trim()
        : 'cotidiana';
    final allTones = <String>{
      'cotidiana',
      'amigable',
      'cercano',
      'tranquilo',
      'ocupado',
      'relajado',
      'profesional',
      'servicial',
      'cálido',
      'directo',
      'precavido',
      'prudente',
      current,
    }.toList();

    return DropdownButton<String>(
      value: current,
      isExpanded: true,
      dropdownColor: visual.surface,
      underline: const SizedBox.shrink(),
      style: TextStyle(fontSize: 12, color: visual.text),
      items: allTones
          .map((t) => DropdownMenuItem(value: t, child: Text(t)))
          .toList(),
      onChanged: (v) {
        if (v != null) setState(() => _respTones[i] = v);
      },
    );
  }

  /// Mantiene el texto secundario legible sobre el fondo del diálogo.
  Widget _label(String t, AutomationVisualPalette visual) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Text(
      t,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.3,
        color: visual.textMuted,
      ),
    ),
  );

  /// Aplica la paleta activa a las ayudas y al borde de los campos editables.
  InputDecoration _dec(String h, AutomationVisualPalette visual) =>
      InputDecoration(
        hintText: h,
        hintStyle: TextStyle(fontSize: 11, color: visual.textMuted),
        filled: true,
        fillColor: visual.inputFill,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(7),
          borderSide: BorderSide(color: visual.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(7),
          borderSide: BorderSide(color: visual.line),
        ),
      );
}
