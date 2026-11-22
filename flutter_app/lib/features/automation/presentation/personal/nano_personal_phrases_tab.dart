/// NANO-PERSONAL-PHRASE-TAB — Pestaña organizada de Frases y Diálogos con filtros de temas.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../personal_agent/application/persona_repository.dart';
import '../../personal_agent/domain/persona_example.dart';
import 'nano_personal_example_card.dart';
import 'nano_personal_liquid_theme.dart';
import 'nano_personal_liquid_controls.dart';
import 'nano_personal_phrase_dialog.dart';
import 'nano_personal_tab_padding.dart';

part 'nano_personal_phrase_actions.part.dart';

class NanoPersonalPhrasesTab extends StatefulWidget {
  const NanoPersonalPhrasesTab({super.key});

  @override
  State<NanoPersonalPhrasesTab> createState() => _NanoPersonalPhrasesTabState();
}

class _NanoPersonalPhrasesTabState extends State<NanoPersonalPhrasesTab> {
  static const _filterTags = [
    'Todas',
    'Saludos',
    'Cotidiano',
    'Reencuentro',
    'Disponibilidad',
    'Planes',
    'Opinión',
    'Despedidas',
    'Cierre',
  ];
  String _activeTag = 'Todas';
  List<PersonaExample> _examples = [];
  bool _loading = true, _writing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadExamples();
  }

  /// Comparte la misma coincidencia entre contadores y lista filtrada.
  bool _matchesTag(PersonaExample example, String tag) {
    if (tag == 'Todas') return true;
    final term = tag.toLowerCase();
    return example.category.toLowerCase().contains(term) ||
        example.intent.toLowerCase().contains(term);
  }

  /// Conserva el estado de cada diálogo al actualizar o cambiar de filtro.
  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final liquid = NanoPersonalLiquidPalette.of(context);
    final displayed = _examples.where((e) => _matchesTag(e, _activeTag));

    return ListView(
      padding: nanoPersonalTabPadding(context),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (_writing) const LinearProgressIndicator(),
        if (_error != null)
          TextButton(
            onPressed: _loadExamples,
            child: Text('$_error Reintentar'),
          ),
        // Selector horizontal de Temas / Categorías
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _filterTags.map((t) {
              final isSel = _activeTag == t;
              final count = _examples.where((e) => _matchesTag(e, t)).length;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: NanoGlassChip(
                  label: '$t ($count)',
                  selected: isSel,
                  onTap: () => setState(() => _activeTag = t),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: NanoGlassButton(
            onPressed: _writing ? null : () => _addOrEditPhrase(),
            icon: CupertinoIcons.add,
            label: 'Agregar diálogo e intención',
          ),
        ),
        const SizedBox(height: 16),
        if (displayed.isEmpty && _error == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
            child: Center(
              child: Text(
                'No hay diálogos en esta categoría.\nToca "Agregar diálogo" para crear uno.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: liquid.secondaryText,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
            ),
          )
        else
          ...displayed.map(
            (ex) => NanoPersonalExampleCard(
              key: ValueKey(ex.id),
              example: ex,
              onToggleEnabled: _writing ? null : (v) => _toggleEnabled(ex, v),
              onEdit: _writing ? null : () => _addOrEditPhrase(ex),
              onAddResponse: _writing ? null : () => _addResponseQuickly(ex),
              onDelete: _writing ? null : () => _deletePhrase(ex),
            ),
          ),
      ],
    );
  }
}
