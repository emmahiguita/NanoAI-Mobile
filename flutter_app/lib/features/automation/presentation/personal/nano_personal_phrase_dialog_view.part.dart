part of 'nano_personal_phrase_dialog.dart';

/// Composicion del formulario separada del ciclo de vida del editor.
extension _NanoPersonalPhraseDialogView on _NanoPersonalPhraseDialogState {
  /// Presenta el editor conservando sus controladores y el guardado existente.
  Widget _buildDialog(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final isEdit = widget.existing != null;

    return AlertDialog(
      backgroundColor: visual.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: visual.outline.withValues(alpha: 0.35)),
      ),
      titlePadding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18),
      actionsPadding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      title: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: visual.accent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isEdit ? 'Editar Diálogo' : 'Nuevo Diálogo Conversacional',
              style: TextStyle(
                color: visual.text,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              _label('Tema o etiqueta', visual),
              Wrap(
                spacing: 5,
                children: _availableTags
                    .map(
                      (t) => ChoiceChip(
                        label: Text(
                          t,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: _selectedTag == t
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        selected: _selectedTag == t,
                        selectedColor: visual.accent.withValues(alpha: 0.25),
                        onSelected: (v) => setState(() => _selectedTag = t),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              _label('Mensaje entrante', visual),
              TextField(
                controller: _triggerCtrl,
                style: TextStyle(color: visual.text, fontSize: 12),
                decoration: _dec('Ej: ¿Cómo estás? / Hola bro', visual),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _inVariantsCtrl,
                style: TextStyle(color: visual.text, fontSize: 10.5),
                decoration: _dec(
                  'Variantes parecidas (separadas por coma)',
                  visual,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  _label('Respuestas posibles (${_respCtrls.length})', visual),
                  TextButton(
                    onPressed: _addOption,
                    child: const Text('Agregar opción'),
                  ),
                ],
              ),
              for (int i = 0; i < _respCtrls.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: visual.inputFill,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: visual.line),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Opción ${i + 1}',
                              style: TextStyle(
                                color: visual.accent,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (_respCtrls.length > 1)
                            IconButton(
                              tooltip: 'Quitar opción ${i + 1}',
                              onPressed: () => _removeOption(i),
                              color: Theme.of(context).colorScheme.error,
                              icon: const Icon(Icons.close_rounded, size: 17),
                            ),
                        ],
                      ),
                      _toneSelector(i, visual),
                      const SizedBox(height: 2),
                      TextField(
                        controller: _respCtrls[i],
                        maxLines: 2,
                        minLines: 1,
                        style: TextStyle(color: visual.text, fontSize: 11),
                        decoration: _dec('Cómo responderías tú…', visual),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.check_rounded, size: 15),
          label: const Text('Guardar'),
          style: FilledButton.styleFrom(
            backgroundColor: visual.accent,
            foregroundColor: visual.onAccent,
          ),
        ),
      ],
    );
  }
}
