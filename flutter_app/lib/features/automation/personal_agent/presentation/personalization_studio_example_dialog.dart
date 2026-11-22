part of 'personalization_studio_screen.dart';

/// PERSONALIZATION-STUDIO-EXAMPLE-DIALOG — Diálogo de edición de frases e intenciones.
/// - QUÉ HACE: Permite crear o editar frases recibidas, variantes equivalentes y respuestas posibles.
/// - CÓMO FUNCIONA: Gestiona controladores y delega secciones a `_ExampleEditDialogFields`.
class _ExampleEditDialog extends StatefulWidget {
  final PersonaExample? example;
  final bool isTemplate, busy;
  final String initialScope;
  final Map<String, _Scope> scopes;

  const _ExampleEditDialog({
    this.example,
    this.isTemplate = false,
    required this.initialScope,
    required this.scopes,
    this.busy = false,
  });

  @override
  State<_ExampleEditDialog> createState() => _ExampleEditDialogState();
}

class _ExampleEditDialogState extends State<_ExampleEditDialog> {
  late final TextEditingController _triggerCtrl;
  late final List<TextEditingController> _inVarCtrls, _respCtrls;
  late final List<String> _respTones;
  late final List<bool> _respActives;
  late String _scope;
  late ConversationSemanticTag _semanticTag;

  @override
  void initState() {
    super.initState();
    final ex = widget.example;
    _scope = widget.initialScope;
    _semanticTag = ex == null
        ? ConversationSemanticTag.conversation
        : ConversationSemanticTag.fromStorageKey(ex.intent);
    _triggerCtrl = TextEditingController(text: ex?.displayTrigger ?? '');
    final inVars = ex?.incomingVariants ?? [];
    _inVarCtrls = inVars.isEmpty
        ? [TextEditingController(text: ex?.incomingText ?? '')]
        : inVars.map((v) => TextEditingController(text: v)).toList();
    final opts = ex?.responseOptions ?? [];
    if (opts.isNotEmpty) {
      _respCtrls = opts.map((o) => TextEditingController(text: o.text)).toList();
      _respTones = opts.map((o) => o.tone).toList();
      _respActives = opts.map((o) => o.enabled).toList();
    } else {
      final list = (ex?.variants.isNotEmpty ?? false) ? ex!.variants : [''];
      _respCtrls = list.map((v) => TextEditingController(text: v)).toList();
      _respTones = List.filled(list.length, 'cotidiana');
      _respActives = List.filled(list.length, true);
    }
  }

  @override
  void dispose() {
    for (final c in [_triggerCtrl, ..._inVarCtrls, ..._respCtrls]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = NanoThemeExtension.of(context).colors;
    final green = NanoTextColors.forText(const Color(0xFF00E676), colors);
    final cyan = NanoTextColors.forText(const Color(0xFF00D2FF), colors);
    final title = widget.example?.displayTrigger ?? 'Nueva Frase / Intención';

    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(horizontal: 14, vertical: isLandscape ? 6 : 16),
      titlePadding: EdgeInsets.fromLTRB(16, isLandscape ? 8 : 12, 16, isLandscape ? 4 : 6),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      actionsPadding: EdgeInsets.symmetric(horizontal: 12, vertical: isLandscape ? 4 : 8),
      title: Row(
        children: [
          Icon(Icons.forum_outlined, size: 15, color: green),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: size.height * (isLandscape ? 0.76 : 0.70),
          maxWidth: isLandscape ? 520 : 460,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _label('TEXTO / INTENCIÓN RECIBIDA'),
              TextField(
                controller: _triggerCtrl,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white : colors.onSurface,
                ),
                decoration: _dec('Ej: ¿Qué haces?, ¿Cómo estás?'),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<ConversationSemanticTag>(
                initialValue: _semanticTag,
                isExpanded: true,
                decoration: _dec('Etiqueta del diálogo'),
                dropdownColor: isDark ? const Color(0xFF162036) : colors.surface,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10.5,
                  color: isDark ? Colors.white : colors.onSurface,
                ),
                items: [
                  for (final tag in ConversationSemanticTag.values)
                    DropdownMenuItem(value: tag, child: Text(tag.label)),
                ],
                onChanged: (tag) {
                  if (tag != null) setState(() => _semanticTag = tag);
                },
              ),
              const SizedBox(height: 7),
              _buildIncomingVariantsSection(cyan, isDark, colors),
              const SizedBox(height: 8),
              _buildResponsesSection(green),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar', style: TextStyle(fontSize: 11)),
        ),
        FilledButton(
          onPressed: widget.busy ? null : _saveExampleDialog,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          ),
          child: const Text('Guardar frase', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  void _saveExampleDialog() {
    final trigger = _triggerCtrl.text.trim();
    final inVars = [for (final c in _inVarCtrls) if (c.text.trim().isNotEmpty) c.text.trim()];
    final responses = [
      for (int i = 0; i < _respCtrls.length; i++)
        if (_respCtrls[i].text.trim().isNotEmpty)
          PersonaResponseOption(text: _respCtrls[i].text.trim(), enabled: _respActives[i], tone: _respTones[i]),
    ];
    if (responses.isEmpty) return;

    final semantic = _semanticTag == ConversationSemanticTag.conversation
        ? ConversationSemanticClassifier.classify(trigger)
        : _semanticTag;

    Navigator.pop(
      context,
      _ExampleResult(
        scope: _scope,
        input: trigger.isNotEmpty
            ? trigger
            : (inVars.isNotEmpty ? inVars.first : ''),
        body: responses.first.text,
        verified: true,
        enabled: true,
        isTemplate: widget.isTemplate,
        title: semantic.label,
        category: semantic.label,
        intent: semantic.storageKey,
        incomingVariants: inVars,
        variants: [for (final r in responses) r.text],
        responses: responses,
      ),
    );
  }
}
