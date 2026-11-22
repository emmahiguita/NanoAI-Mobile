part of 'personalization_studio_screen.dart';

/// PERSONALIZATION-STUDIO-STYLE-FIELDS — Controles de edición de estilo adaptados a tema.
/// - QUÉ HACE: Renderiza los campos de registro, relación, verbosidad, emojis, jerga y reglas.
/// - CÓMO FUNCIONA: Consume [NanoColors] para asegurar legibilidad WCAG AA en Modo Claro/Oscuro.
extension _StyleEditDialogFieldsExt on _StyleEditDialogState {
  DropdownMenuItem<String> _strItem(String val, String label) =>
      DropdownMenuItem(value: val, child: Text(label, style: const TextStyle(fontSize: 11)));

  InputDecoration _inputDeco(
    NanoColors colors,
    bool isDark,
    String label, {
    String? hint,
  }) {
    final b = OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(
        color: isDark ? const Color(0x1FFFFFFF) : colors.borderPrimaryColor,
        width: 0.8,
      ),
    );
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(fontSize: 10.5, color: colors.textSecondary),
      hintText: hint,
      hintStyle: TextStyle(fontSize: 10, color: colors.textTertiary),
      filled: true,
      fillColor: isDark ? const Color(0x0DFFFFFF) : colors.backgroundSecondary,
      isDense: true,
      border: b,
      enabledBorder: b,
      focusedBorder: b,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    );
  }

  Widget _buildStyleFields(
    BuildContext context,
    bool isOwner,
    bool isDark,
    NanoColors colors,
  ) {
    final dropBg = isDark ? const Color(0xFF162036) : colors.surface;
    final textStyle = TextStyle(fontSize: 11, color: colors.textPrimary);
    final subStyle = TextStyle(fontSize: 9.5, color: colors.textSecondary);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isOwner) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('Aplicar perfil', style: textStyle),
            value: enabled,
            // ignore: invalid_use_of_protected_member
            onChanged: (v) => setState(() => enabled = v),
          ),
          const SizedBox(height: 4),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            isOwner
                ? 'Aprendizaje automático de estilo'
                : 'Aprender de este contacto',
            style: textStyle,
          ),
          subtitle: Text(
            'Sólo usa respuestas tuyas ya enviadas y verificadas.',
            style: subStyle,
          ),
          value: learn,
          // ignore: invalid_use_of_protected_member
          onChanged: (v) => setState(() => learn = v),
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          initialValue: register,
          decoration: _inputDeco(colors, isDark, 'Registro conversacional'),
          isExpanded: true,
          dropdownColor: dropBg,
          style: textStyle,
          items: [
            _strItem('casual', 'Casual auténtico (Natural)'),
            _strItem('close', 'Cercano / Confianza'),
            _strItem('formal', 'Formal y corporativo'),
            _strItem('custom', 'Personalizado por reglas'),
          ],
          // ignore: invalid_use_of_protected_member
          onChanged: (v) => setState(() => register = v!),
        ),
        const SizedBox(height: 6),
        if (!isOwner) ...[
          DropdownButtonFormField<String>(
            initialValue: relationship,
            decoration: _inputDeco(colors, isDark, 'Relación'),
            isExpanded: true,
            dropdownColor: dropBg,
            style: textStyle,
            items: [
              _strItem('known', 'Contacto / Conocido'),
              _strItem('close', 'Amigo cercano'),
              _strItem('family', 'Familiar'),
              _strItem('professional', 'Laboral / Negocios'),
            ],
            // ignore: invalid_use_of_protected_member
            onChanged: (v) => setState(() => relationship = v!),
          ),
          const SizedBox(height: 6),
        ],
        DropdownButtonFormField<ToneVerbosity>(
          initialValue: tone.verbosity,
          decoration: _inputDeco(colors, isDark, 'Longitud de respuesta'),
          isExpanded: true,
          dropdownColor: dropBg,
          style: textStyle,
          items: [
            for (final v in ToneVerbosity.values)
              DropdownMenuItem(
                value: v,
                child: Text(v.name.toUpperCase(), style: const TextStyle(fontSize: 11)),
              ),
          ],
          // ignore: invalid_use_of_protected_member
          onChanged: (v) => setState(() => tone = tone.copyWith(verbosity: v)),
        ),
        const SizedBox(height: 5),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text('Emojis moderados y naturales', style: textStyle),
          value: tone.emojis,
          // ignore: invalid_use_of_protected_member
          onChanged: (v) => setState(() => tone = tone.copyWith(emojis: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text('Vocabulario coloquial propio (jerga)', style: textStyle),
          subtitle: Text('Solo cuando encaje naturalmente.', style: subStyle),
          value: slang,
          // ignore: invalid_use_of_protected_member
          onChanged: (v) => setState(() => slang = v),
        ),
        const SizedBox(height: 5),
        DropdownButtonFormField<String>(
          initialValue: usesName,
          decoration: _inputDeco(colors, isDark, 'Uso del nombre de contacto'),
          isExpanded: true,
          dropdownColor: dropBg,
          style: textStyle,
          items: [
            _strItem('natural', 'Solo cuando sea natural'),
            _strItem('never', 'Omitir nombre en saludos'),
          ],
          // ignore: invalid_use_of_protected_member
          onChanged: (v) => setState(() => usesName = v!),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _custom,
          maxLength: 240,
          maxLines: 2,
          style: textStyle,
          decoration: _inputDeco(
            colors,
            isDark,
            'Instrucciones adicionales de estilo',
            hint: 'Breve, dinámico, sin frases de operador…',
          ),
        ),
      ],
    );
  }
}
