// browser_tab_notifier.dart — Estado reactivo y persistencia de pestañas de Nano Browser.
//
// QUÉ HACE:
// Administra las pestañas abiertas (estándar, privadas efímeras y aisladas de agente),
// persistiendo las pestañas durables y limpiando perfiles privados huérfanos al iniciar.
//
// CÓMO FUNCIONA:
// Cuando se construye sin `initialState` (producción), hidrata desde `SharedPreferences`
// mediante [_BrowserTabStorage], aplica escritura diferida (250 ms) solo ante cambios
// durables y ejecuta `BrowserProfileManager.instance.sweepOrphanPrivateProfiles`.
//
// POR QUÉ EXISTE:
// Evita perder las pestañas abiertas al cerrar la app sin comprometer pestañas privadas (< 195 líneas).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/browser_tab_model.dart';
import '../domain/browser_url_resolver.dart';
import '../infrastructure/browser_profile_manager.dart';

part 'browser_tab_state.part.dart';
part 'browser_tab_storage.dart';

class BrowserTabNotifier extends StateNotifier<BrowserTabState> {
  static int _counter = 1;
  static String _generateId() => 'tab_${DateTime.now().microsecondsSinceEpoch}_${_counter++}';

  BrowserTabNotifier([BrowserTabState? initialState])
      : _persistEnabled = initialState == null,
        super(initialState ?? _BrowserTabStorage.defaultInitialState) {
    if (_persistEnabled) {
      _prefs = SharedPreferences.getInstance();
      unawaited(_hydrateAndSweep());
    }
  }

  final bool _persistEnabled;
  Future<SharedPreferences>? _prefs;
  Timer? _persistTimer;
  final List<BrowserTabModel> _closedTabs = [];

  bool get canReopenClosedTab => _closedTabs.isNotEmpty;

  /// Lectura segura del estado actual desde callbacks asíncronos sin depender de un Ref efímero.
  BrowserTabState get currentState => state;

  Future<void> _hydrateAndSweep() async {
    try {
      final prefs = await _prefs!;
      if (!mounted) return;
      final restored = _BrowserTabStorage.restore(prefs, state);
      if (restored != null) state = restored;
    } catch (_) {
      // Mantiene las pestañas iniciales si el almacenamiento falla.
    }
    if (mounted) unawaited(_BrowserTabStorage.sweepOrphanProfiles(state));
  }

  void _schedulePersist() {
    if (!_persistEnabled || _prefs == null) return;
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted && _prefs != null) {
        unawaited(_BrowserTabStorage.write(_prefs!, state));
      }
    });
  }

  @override
  void dispose() {
    _persistTimer?.cancel();
    super.dispose();
  }

  /// Crea una pestaña estándar o vinculada al perfil aislado indicado.
  String addTab({
    String? initialUrl,
    String profileId = BrowserProfileManager.defaultProfile,
  }) {
    final res = _BrowserTabTransitions.appendNewTab(
      state, newId: _generateId(), initialUrl: initialUrl, profileId: profileId,
    );
    state = res.state;
    if (!res.tab.isPrivate) _schedulePersist();
    return res.tab.id;
  }

  /// Crea una pestaña con perfil privado efímero que se destruye al cerrarla.
  String addPrivateTab({String? initialUrl}) {
    final profileId = BrowserProfileManager.instance.newPrivateProfileId();
    unawaited(BrowserProfileManager.instance.prepareProfile(profileId));
    return addTab(initialUrl: initialUrl, profileId: profileId);
  }

  /// Crea una pestaña aislada en el perfil dedicado de un agente de automatización.
  String addAgentTab(String agentId, {String? initialUrl}) {
    final profileId = BrowserProfileManager.instance.agentProfileId(agentId);
    unawaited(BrowserProfileManager.instance.prepareProfile(profileId));
    return addTab(initialUrl: initialUrl, profileId: profileId);
  }

  /// Reordena una pestaña en la lista mediante drag-and-drop.
  void reorderTab(int oldIndex, int newIndex) {
    final reordered = _BrowserTabTransitions.reorder(state, oldIndex, newIndex);
    if (reordered == null) return;
    state = reordered;
    _schedulePersist();
  }

  /// Cierra la pestaña y, si usaba un perfil privado efímero, destruye sus datos aislados.
  void closeTab(String tabId) {
    final outcome = _BrowserTabTransitions.computeClose(state, tabId, _generateId);
    if (outcome.resetSingleTabId != null) {
      updateTabById(
        outcome.resetSingleTabId!,
        url: BrowserUrlResolver.homePageUrl, title: 'Inicio - Google',
        progress: 0.0, isLoading: false, canGoBack: false, canGoForward: false,
        isRendererUnresponsive: false, profileId: BrowserProfileManager.defaultProfile,
        clearError: true,
      );
      return;
    }
    if (outcome.closedSnapshot != null) {
      _closedTabs.insert(0, outcome.closedSnapshot!);
      if (_closedTabs.length > 10) _closedTabs.removeLast();
    }
    if (outcome.nextState != null) {
      state = outcome.nextState!;
      _schedulePersist();
    }
    if (outcome.orphanPrivateProfileId != null) {
      unawaited(BrowserProfileManager.instance.destroyProfile(outcome.orphanPrivateProfileId!));
    }
  }

  /// Restaura la última pestaña estándar cerrada con un nuevo identificador limpio.
  String? reopenLastClosedTab() {
    if (_closedTabs.isEmpty) return null;
    final newId = _generateId();
    final restored = _closedTabs.removeAt(0).copyWith(id: newId);
    state = state.copyWith(tabs: [...state.tabs, restored], activeTabId: newId);
    _schedulePersist();
    return newId;
  }

  void selectTab(String tabId) {
    if (state.tabs.any((t) => t.id == tabId) && state.activeTabId != tabId) {
      state = state.copyWith(activeTabId: tabId);
      _schedulePersist();
    }
  }

  void updateActiveTab({
    String? url, String? title, String? faviconUrl, bool? isLoading,
    double? progress, bool? canGoBack, bool? canGoForward, bool? isSecure,
    double? zoomLevel, bool? isGridView, bool? hasError, String? errorMessage,
    int? errorCode, String? profileId, bool? isRendererUnresponsive, bool clearError = false,
  }) => updateTabById(
    state.activeTabId,
    url: url, title: title, faviconUrl: faviconUrl, isLoading: isLoading,
    progress: progress, canGoBack: canGoBack, canGoForward: canGoForward,
    isSecure: isSecure, zoomLevel: zoomLevel, isGridView: isGridView, hasError: hasError,
    errorMessage: errorMessage, errorCode: errorCode, profileId: profileId,
    isRendererUnresponsive: isRendererUnresponsive, clearError: clearError,
  );

  void updateTabById(
    String tabId, {
    String? url, String? title, String? faviconUrl, bool? isLoading,
    double? progress, bool? canGoBack, bool? canGoForward, bool? isSecure,
    double? zoomLevel, bool? isGridView, bool? hasError, String? errorMessage,
    int? errorCode, String? profileId, bool? isRendererUnresponsive, bool clearError = false,
  }) {
    final diff = _BrowserTabTransitions.applyUpdate(
      state,
      tabId,
      url: url, title: title, faviconUrl: faviconUrl, isLoading: isLoading,
      progress: progress, canGoBack: canGoBack, canGoForward: canGoForward,
      isSecure: isSecure, zoomLevel: zoomLevel, isGridView: isGridView, hasError: hasError,
      errorMessage: errorMessage, errorCode: errorCode, profileId: profileId,
      isRendererUnresponsive: isRendererUnresponsive, clearError: clearError,
    );
    if (diff == null) return;
    state = diff.state;
    if (!diff.next.isPrivate && _BrowserTabStorage.hasDurableChange(diff.prev, diff.next)) {
      _schedulePersist();
    }
  }
}

final browserTabProvider =
    StateNotifierProvider<BrowserTabNotifier, BrowserTabState>(
      (ref) => BrowserTabNotifier(),
    );
