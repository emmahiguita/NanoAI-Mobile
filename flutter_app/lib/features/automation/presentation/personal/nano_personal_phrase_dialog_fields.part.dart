part of 'nano_personal_phrase_dialog.dart';

/// Estilos y selector de tono utilizados por el editor existente.
extension _NanoPersonalPhraseDialogFields on _NanoPersonalPhraseDialogState {
  /// Selector de tono blindado contra fallos de aserción en DropdownButton
  Widget _toneSelector(int i) {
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
      isDense: true,
      dropdownColor: const Color(0xFF1E293B),
      underline: const SizedBox.shrink(),
      style: const TextStyle(fontSize: 9.5, color: Colors.white70),
      items: allTones
          .map(
            (t) => DropdownMenuItem(
              value: t,
              child: Text(t, style: const TextStyle(fontSize: 9.5)),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v != null) setState(() => _respTones[i] = v);
      },
    );
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Text(
      t,
      style: const TextStyle(
        fontSize: 8,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.3,
        color: Colors.white60,
      ),
    ),
  );

  InputDecoration _dec(String h) => InputDecoration(
    hintText: h,
    hintStyle: const TextStyle(fontSize: 10, color: Colors.white30),
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.05),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(7),
      borderSide: const BorderSide(color: Colors.white12),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(7),
      borderSide: const BorderSide(color: Colors.white12),
    ),
  );
}
