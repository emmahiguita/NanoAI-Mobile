part of 'task_orchestrator.dart';

/// Escalado visual acotado y anclaje al ScreenGraph para navegación.
///
/// Qué hace: cuando el navegador estructural no puede decidir, busca conceptos
/// visibles (chats, buscar, entidad objetivo) y revalida que el nodo hallado
/// corresponda a un control clicable real del `ScreenGraph`.
/// Cómo funciona: limita las observaciones a 3 conceptos por decisión fallida,
/// exige ancla clicable no editable/no seleccionada y construye un selector
/// determinista (`pkg`, `id`, `desc`/`text`).
/// Por qué existe: evita tocar coordenadas inferidas y mantiene el escalado
/// visual separado de la máquina de pasos.
extension _TaskOrchestratorNavPerception on TaskOrchestrator {
  Future<NavigationDecision?> _perceivedNavigationDecision(
    CurrentSituation current,
    NavigationGoal goal,
    NavigationDecision fallback,
  ) async {
    if (current.packageName != goal.targetPackage) return null;
    final budget = _PerceptionStepBudget();
    for (final concept in _perceptionConcepts(current, goal)) {
      final observation = await _observePerceivedTarget(current, concept, budget);
      if (observation == null) continue;
      final (result, graph) = observation;
      final grounded = _groundPerceivedObject(graph, result.object);
      if (grounded == null ||
          grounded.editable ||
          grounded.isEditableRole ||
          _selectedInChain(graph, grounded)) {
        continue;
      }
      final selector = _selectorForPerceivedObject(graph, grounded);
      if (selector == null) continue;
      final source =
          result.evidence.isEmpty ? 'percepción' : result.evidence.last.source.name;
      return NavigationDecision.act(
        diff: fallback.diff,
        action: NavigationAction.tap(selector),
        reason: 'destino "$concept" observado por $source y revalidado',
      );
    }
    return null;
  }

  List<String> _perceptionConcepts(
    CurrentSituation current,
    NavigationGoal goal,
  ) {
    const conversationTerms = {
      'chats', 'mensajes', 'conversaciones', 'messages', 'conversations',
    };
    const searchTerms = {'buscar', 'busca', 'search', 'find'};
    String? conversationConcept;
    String? searchConcept;

    for (final object in current.structuralEvidence.objects) {
      if (!object.visible) continue;
      for (final raw in [object.description, object.text, object.label]) {
        final value = raw.trim();
        if (value.isEmpty) continue;
        final normalized = value.replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
        final firstSegment = normalized.split(RegExp(r'[,;|•·]')).first.trim();
        if (conversationConcept == null &&
            (conversationTerms.contains(normalized) ||
                conversationTerms.contains(firstSegment))) {
          conversationConcept = value;
        }
        if (searchConcept == null &&
            (searchTerms.contains(normalized) ||
                searchTerms.contains(firstSegment))) {
          searchConcept = value;
        }
      }
    }

    final concepts = <String>{
      if (conversationConcept != null) conversationConcept,
      if (goal.targetEntity case final entity?) entity,
      if (searchConcept != null) searchConcept,
    };
    return List.unmodifiable(concepts.take(3));
  }

  NanoUiObject? _groundPerceivedObject(
    ScreenGraph graph,
    NanoUiObject perceived,
  ) {
    NanoUiObject? observed;
    if (perceived.sourceIndex >= 0) {
      for (final o in graph.objects) {
        if (o.sourceIndex == perceived.sourceIndex &&
            o.windowId == perceived.windowId &&
            o.bounds.left == perceived.bounds.left &&
            o.bounds.top == perceived.bounds.top &&
            o.bounds.right == perceived.bounds.right &&
            o.bounds.bottom == perceived.bounds.bottom) {
          observed = o;
          break;
        }
      }
    } else {
      final x = perceived.bounds.centerX;
      final y = perceived.bounds.centerY;
      final spatial = graph.objects
          .where((o) =>
              o.visible &&
              o.enabled &&
              o.bounds.left <= x &&
              x <= o.bounds.right &&
              o.bounds.top <= y &&
              y <= o.bounds.bottom)
          .toList(growable: false)
        ..sort((a, b) =>
            (a.bounds.width * a.bounds.height)
                .compareTo(b.bounds.width * b.bounds.height));
      final byTapTarget = <String, NanoUiObject>{};
      for (final anchor in spatial) {
        final target = _clickableTarget(graph, anchor);
        if (target != null) byTapTarget.putIfAbsent(target.id, () => anchor);
      }
      if (byTapTarget.length == 1) observed = byTapTarget.values.single;
    }
    if (observed == null) return null;
    return _clickableTarget(graph, observed) == null ? null : observed;
  }

  NanoUiObject? _clickableTarget(ScreenGraph graph, NanoUiObject anchor) {
    var current = anchor;
    for (var depth = 0; depth < 6; depth++) {
      if (current.visible && current.enabled && current.clickable) return current;
      final parent = graph.parentOf(current.id);
      if (parent == null) return null;
      current = parent;
    }
    return null;
  }

  String? _selectorForPerceivedObject(ScreenGraph graph, NanoUiObject anchor) {
    final target = _clickableTarget(graph, anchor);
    if (target == null) return null;
    (String, String)? semantic;
    for (final identity in <(String, String)>[
      ('desc', anchor.description),
      ('text', anchor.text),
      ('desc', target.description),
      ('text', target.text),
    ]) {
      final value = identity.$2.trim();
      if (value.isEmpty || value.contains(';')) continue;
      semantic = identity;
      break;
    }
    final resource =
        anchor.resourceId.isNotEmpty ? anchor.resourceId : target.resourceId;
    final resourceUnique = resource.isNotEmpty &&
        !resource.contains(';') &&
        graph.objects
                .where((o) => o.visible && o.enabled && o.resourceId == resource)
                .length ==
            1;
    if (semantic == null && !resourceUnique) return null;

    return <String>[
      if (target.packageName.isNotEmpty) 'pkg=${target.packageName}',
      if (resource.isNotEmpty && !resource.contains(';')) 'id=$resource',
      if (semantic != null) '${semantic.$1}=${semantic.$2.trim()}',
      'editable=false',
    ].join(';');
  }

  bool _selectedInChain(ScreenGraph graph, NanoUiObject anchor) {
    var current = anchor;
    for (var depth = 0; depth < 6; depth++) {
      if (current.selected || current.checked) return true;
      final parent = graph.parentOf(current.id);
      if (parent == null) return false;
      current = parent;
    }
    return false;
  }
}
