part of 'business_profile_edit_dialog.dart';

extension _BusinessProfileEditFields on _BusinessProfileEditDialogState {
  Widget _buildHeader(AutomationVisualPalette visual) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
    child: Row(
      children: [
        Icon(Icons.schema_outlined, color: visual.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Perfil comercial',
                style: TextStyle(
                  color: visual.text,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              Text(
                'Reglas, preguntas frecuentes y atención automática',
                style: TextStyle(color: visual.textMuted, fontSize: 11.5),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Cerrar',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    ),
  );

  Widget _buildFields(AutomationVisualPalette visual) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        value: _autoReply,
        title: const Text('Responder automáticamente'),
        subtitle: const Text(
          'Si se desactiva, Nano prepara el borrador para tu revisión.',
        ),
        onChanged: (value) => setState(() => _autoReply = value),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          Expanded(child: _field('Idioma', _locale)),
          const SizedBox(width: 8),
          Expanded(child: _field('Moneda', _currency)),
        ],
      ),
      _field('Zona horaria', _timezone),
      _field('Mensaje de pase a asesor', _handoff, maxLines: 2),
      _field('Pedir aprobación humana desde monto', _approval, number: true),
      _field('Preguntas frecuentes (palabras ; => respuesta)', _faq, maxLines: 4),
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(top: 6),
          title: Text(
            'Configuración avanzada',
            style: TextStyle(
              color: visual.text,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            'Sector, intenciones, flujos y reglas del agente',
            style: TextStyle(color: visual.textMuted, fontSize: 11),
          ),
          children: [
            _readonly('Sector', widget.initial.sector, visual),
            _field('Intenciones (separadas por coma)', _intents, maxLines: 2),
            _field('Herramientas declaradas', _tools, maxLines: 2),
            _field('Automatizaciones bloqueadas', _blocked, maxLines: 2),
            _field('Flujos (id | INTENT | slots | pasos)', _dialogues, maxLines: 4),
            _field('Reglas (id | condición | acción | prioridad)', _rules, maxLines: 3),
            Row(
              children: [
                Expanded(child: _field('Confianza mínima', _confidence, number: true)),
                const SizedBox(width: 8),
                Expanded(child: _field('Máx. pasos', _maxSteps, number: true)),
              ],
            ),
          ],
        ),
      ),
      if (_error.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            _error,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 12,
            ),
          ),
        ),
    ],
  );

  Widget _field(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    bool number = false,
  }) {
    final visual = AutomationVisual.of(context);
    final fill = visual.isDark
        ? const Color(0xFF1E293B)
        : const Color(0xFFF8FAFC);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: visual.outline.withValues(alpha: 0.55)),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: visual.text,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            maxLines: maxLines,
            cursorColor: visual.accent,
            style: TextStyle(
              color: visual.text,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
            keyboardType: number
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            decoration: InputDecoration(
              filled: true,
              fillColor: fill,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: border,
              enabledBorder: border,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: visual.accent, width: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _readonly(
    String label,
    String value,
    AutomationVisualPalette visual,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: visual.textMuted, fontSize: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: visual.outline.withValues(alpha: 0.45)),
        ),
        isDense: true,
      ),
      child: Text(
        value,
        style: TextStyle(color: visual.text, fontWeight: FontWeight.w600),
      ),
    ),
  );
}
