part of 'personalization_studio_screen.dart';

// personalization_studio_content_actions.part.dart — Edición de frases, respuestas y memorias.
//
// QUÉ HACE:
// Encapsula los flujos de edición de ejemplos (`_editExample`), adición rápida de respuestas
// (`_addResponseToExample`) y edición/alta de memorias (`_editMemory`) en el Estudio Personal.
//
// CÓMO FUNCIONA:
// Extiende `_PersonalizationStudioScreenState` reutilizando `_run` y `_repo` (SQLite).
//
// POR QUÉ EXISTE:
// Divide el CRUD de contenido del CRUD de contactos/scopes para mantener cada archivo < 200 líneas (SRP).

extension _PersonalizationStudioContentActions on _PersonalizationStudioScreenState {
  Future<void> _editExample({
    PersonaExample? example,
    bool template = false,
  }) async {
    final res = await showDialog<_ExampleResult>(
      context: context,
      builder: (_) => _ExampleEditDialog(
        example: example,
        isTemplate: example?.isTemplate ?? template,
        initialScope: example?.personaKey ?? _scope,
        scopes: _scopes,
        busy: _busy || _importing,
      ),
    );
    if (res == null || res.body.isEmpty) return;
    await _run(() async {
      final tone = {
        ...?example?.tone,
        'enabled': '${res.enabled}',
        'sourceContact': example?.tone['sourceContact'] ?? res.scope,
        'observedAt': example?.tone['observedAt'] ?? '',
        'ownerVerified': '${res.verified}',
        'kind': res.isTemplate
            ? 'template'
            : res.input.isEmpty
            ? 'style'
            : 'paired',
        if (res.title.isNotEmpty) 'title': res.title,
        if (res.category.isNotEmpty) 'category': res.category,
        if (res.intent.isNotEmpty) 'intent': res.intent,
        if (res.incomingVariants.isNotEmpty) 'incomingVariants': jsonEncode(res.incomingVariants),
        if (res.variants.isNotEmpty) 'variants': jsonEncode(res.variants),
        if (res.responses.isNotEmpty)
          'responses': jsonEncode(res.responses.map((r) => r.toMap()).toList()),
      };
      if (example == null) {
        await _repo.addExample(
          personaKey: res.scope,
          body: res.body,
          incomingText: res.input,
          tone: tone,
          source: res.isTemplate ? 'template' : 'manual',
        );
      } else {
        await _repo.updateExample(
          example,
          body: res.body,
          incomingText: res.input,
          tone: tone,
          scopeKey: res.scope,
        );
      }
      _notice(
        example == null ? '¡Frase aprendida para Nano Personal!' : 'Frase actualizada.',
      );
    });
  }

  Future<void> _addResponseToExample(PersonaExample example) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _SingleInputDialog(
        title: 'Agregar respuesta a "${example.displayTrigger}"',
        labelText: 'Nueva respuesta posible',
        hintText: 'Escribe tu forma de responder',
        confirmText: 'Agregar',
        maxLines: 2,
        maxLength: 200,
      ),
    );
    if (text == null || text.trim().isEmpty) return;
    final trimmed = text.trim();
    await _run(() async {
      final currentOpts = [
        ...example.responseOptions,
        PersonaResponseOption(text: trimmed),
      ];
      final tone = {
        ...example.tone,
        'variants': jsonEncode(currentOpts.map((r) => r.text).toList()),
        'responses': jsonEncode(currentOpts.map((r) => r.toMap()).toList()),
      };
      await _repo.updateExample(example, tone: tone);
      _notice('Respuesta agregada a "${example.displayTrigger}".');
    });
  }

  Future<void> _editMemory([PersonalMemory? memory]) async {
    final res = await showDialog<_MemoryResult>(
      context: context,
      builder: (_) => _MemoryEditDialog(
        memory: memory,
        initialScope: memory?.scopeKey ?? _scope,
        scopes: _scopes,
        busy: _busy || _importing,
      ),
    );
    if (res == null) return;
    await _run(
      () => _repo.savePersonalMemory(
        PersonalMemory(
          id: memory?.id ?? -1,
          scopeKey: res.scope,
          key: res.key,
          value: res.value,
          kind: res.kind,
          observedAt: res.observedAt.millisecondsSinceEpoch,
          metadata: {
            ...?memory?.metadata,
            'source': memory?.metadata['source'] ?? 'manual',
            'ownerVerified': 'true',
            'sourceContact': memory?.metadata['sourceContact'] ?? res.scope,
            'enabled': '${res.enabled}',
            'expiresAt': res.expiresAt?.toIso8601String() ?? '',
          },
        ),
      ),
    );
  }
}
