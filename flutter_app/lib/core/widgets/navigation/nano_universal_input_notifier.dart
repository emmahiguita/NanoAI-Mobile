part of 'nano_universal_input.dart';

class NanoUniversalInputNotifier
    extends StateNotifier<NanoUniversalInputConfig> {
  NanoUniversalInputNotifier() : super(const NanoUniversalInputConfig());

  /// Config por ámbito con `scopeId` (una por pestaña/pantalla). El frame del
  /// shell deriva la config del destino ACTIVO desde aquí: como las branches
  /// viven en un IndexedStack y no reciben señal al cambiar de pestaña, sin
  /// slots el último scope montado pisaba a los demás (p.ej. Models dejaba
  /// su búsqueda activa al ir a Chat).
  final Map<String, NanoUniversalInputConfig> _byScope = {};
  final Map<String, Object> _ownerByScope = {};
  String? _activeScopeId;

  static const _rootBranchScopes = {
    'automation',
    'models',
    'terminal',
    'settings',
    'browser',
  };

  /// Config guardada para [scopeId], o la config de subruta activa si aplica.
  NanoUniversalInputConfig slotFor(String scopeId) {
    if (scopeId.startsWith('branch_subroute_')) {
      final active = _activeScopeId;
      if (active == null || !_rootBranchScopes.contains(active)) {
        return state;
      }
      return const NanoUniversalInputConfig();
    }
    return _byScope[scopeId] ?? const NanoUniversalInputConfig();
  }

  void setConfig(
    NanoUniversalInputConfig config, {
    String? scopeId,
    Object? owner,
  }) {
    _activeScopeId = scopeId;
    if (scopeId != null) {
      final sameOwner = owner == null || identical(_ownerByScope[scopeId], owner);
      if (owner != null) _ownerByScope[scopeId] = owner;
      final prev = _byScope[scopeId];
      if (prev != null && sameOwner && _sameData(prev, config)) {
        // NAV-UI-AUDIT-01 — mismos DATOS y mismo propietario: refrescar closures sin rebuild extra.
        _byScope[scopeId] = config;
        return;
      }
      _byScope[scopeId] = config;
    } else {
      if (state == config) return;
    }
    // Asigna state para que Riverpod notifique a los observadores (NanoNavigationPanel)
    state = config;
  }

  /// Compara SOLO los campos de datos (nunca closures): dos configs del
  /// mismo scope con los mismos datos no requieren notificación.
  static bool _sameData(
    NanoUniversalInputConfig a,
    NanoUniversalInputConfig b,
  ) =>
      a.toolControls == b.toolControls &&
      a.toolContext == b.toolContext &&
      a.submitLabel == b.submitLabel &&
      a.hint == b.hint &&
      a.initialText == b.initialText &&
      (a.onSubmit == null) == (b.onSubmit == null) &&
      (a.onVoice == null) == (b.onVoice == null) &&
      a.isGenerating == b.isGenerating &&
      a.isListening == b.isListening &&
      a.isVoiceConversationActive == b.isVoiceConversationActive &&
      a.clearOnSubmit == b.clearOnSubmit &&
      a.keepFocusOnSubmit == b.keepFocusOnSubmit &&
      a.keepDockVisible == b.keepDockVisible &&
      identical(a.controller, b.controller) &&
      identical(a.focusNode, b.focusNode);

  /// Olvida el slot del ámbito desmontado solo si sigue perteneciendo a [owner].
  void removeScope(
    String scopeId, {
    NanoUniversalInputConfig? expected,
    Object? owner,
  }) {
    if (owner != null && !identical(_ownerByScope[scopeId], owner)) return;
    // Un ámbito antiguo no puede borrar la entrada de otra pantalla con el mismo id.
    if (expected != null && !identical(_byScope[scopeId], expected)) return;
    _ownerByScope.remove(scopeId);
    final removed = _byScope.remove(scopeId);
    if (_activeScopeId == scopeId) _activeScopeId = null;
    if (identical(state, removed)) reset();
  }

  /// True si [config] sigue siendo la config global activa (para que el
  /// dispose de un scope sin id no pise una config más reciente).
  bool isActive(NanoUniversalInputConfig config) => state == config;

  void reset() {
    _activeScopeId = null;
    const fresh = NanoUniversalInputConfig();
    if (state == fresh) return;
    state = fresh;
  }
}

/// Provider global que expone la configuración activa para la barra cósmica.
final nanoUniversalInputProvider =
    StateNotifierProvider<NanoUniversalInputNotifier, NanoUniversalInputConfig>(
      (ref) => NanoUniversalInputNotifier(),
    );

/// Solicitud transitoria de dictado en 1 toque desde la barra colapsada.
/// NanoNavSearchPanel la consume al expandirse para iniciar voz sin doble toque.
final nanoVoiceDictationRequestProvider = StateProvider<bool>((ref) => false);

/// Solicitud transitoria para abrir el menú + al expandir la barra universal.
final nanoAttachSheetRequestProvider = StateProvider<bool>((ref) => false);
