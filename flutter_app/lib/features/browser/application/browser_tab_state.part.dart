part of 'browser_tab_notifier.dart';

// browser_tab_state.part.dart — Estado inmutable y transiciones puras de pestañas.
//
// QUÉ HACE:
// Define [BrowserTabState] y las funciones puras de transición (`closeTab`, `reorder`,
// `applyFieldUpdates`) para mantener `browser_tab_notifier.dart` enfocado en la orquestación.
//
// CÓMO FUNCIONA:
// Calcula el nuevo [BrowserTabState] e identifica perfiles privados efímeros que deben
// purgarse en `BrowserProfileManager` sin acoplar mutaciones de UI con IO.
//
// POR QUÉ EXISTE:
// Separa la lógica determinista de estado del ciclo de vida de `SharedPreferences` (< 195 líneas).

/// Estado inmutable de las pestañas activas de Nano Browser.
class BrowserTabState {
  final List<BrowserTabModel> tabs;
  final String activeTabId;

  const BrowserTabState({required this.tabs, required this.activeTabId});

  BrowserTabModel get activeTab => tabs.firstWhere(
    (t) => t.id == activeTabId,
    orElse: () => tabs.isNotEmpty
        ? tabs.first
        : const BrowserTabModel(id: 'default', url: BrowserUrlResolver.homePageUrl),
  );

  BrowserTabState copyWith({List<BrowserTabModel>? tabs, String? activeTabId}) =>
      BrowserTabState(tabs: tabs ?? this.tabs, activeTabId: activeTabId ?? this.activeTabId);
}

/// Resultado determinista al cerrar una pestaña (nuevo estado + perfil privado + copia restaurable).
class _CloseTabOutcome {
  final BrowserTabState? nextState;
  final String? resetSingleTabId;
  final String? orphanPrivateProfileId;
  final BrowserTabModel? closedSnapshot;

  const _CloseTabOutcome({
    this.nextState,
    this.resetSingleTabId,
    this.orphanPrivateProfileId,
    this.closedSnapshot,
  });
}

abstract final class _BrowserTabTransitions {
  /// Construye el nuevo estado al añadir una pestaña con URL normalizada.
  static ({BrowserTabState state, BrowserTabModel tab}) appendNewTab(
    BrowserTabState state, {
    required String newId,
    required String? initialUrl,
    required String profileId,
  }) {
    final url = BrowserUrlResolver.resolveUrl(initialUrl ?? BrowserUrlResolver.homePageUrl);
    final tab = BrowserTabModel(
      id: newId,
      url: url,
      title: BrowserUrlResolver.extractHost(url),
      profileId: profileId,
    );
    return (
      state: state.copyWith(tabs: [...state.tabs, tab], activeTabId: newId),
      tab: tab,
    );
  }

  /// Reordena de forma inmutable una pestaña entre [oldIndex] y [newIndex].
  static BrowserTabState? reorder(BrowserTabState state, int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.tabs.length) return null;
    if (newIndex < 0 || newIndex > state.tabs.length) return null;
    final adjusted = oldIndex < newIndex ? newIndex - 1 : newIndex;
    final updatedTabs = List<BrowserTabModel>.from(state.tabs);
    final item = updatedTabs.removeAt(oldIndex);
    updatedTabs.insert(adjusted, item);
    return state.copyWith(tabs: updatedTabs);
  }

  /// Calcula el cierre de [tabId] preservando al menos una pestaña activa.
  static _CloseTabOutcome computeClose(
    BrowserTabState state,
    String tabId,
    String Function() generateId,
  ) {
    final closing = state.tabs.where((t) => t.id == tabId).firstOrNull;
    if (closing == null) return const _CloseTabOutcome();
    if (state.tabs.length <= 1) {
      final current = state.activeTab;
      if (current.hasIsolatedProfile) {
        final home = BrowserTabModel(
          id: generateId(),
          url: BrowserUrlResolver.homePageUrl,
          title: 'Inicio - Google',
        );
        return _CloseTabOutcome(
          nextState: BrowserTabState(tabs: [home], activeTabId: home.id),
          orphanPrivateProfileId: current.isPrivate ? current.profileId : null,
        );
      }
      return _CloseTabOutcome(resetSingleTabId: current.id);
    }

    final newTabs = state.tabs.where((t) => t.id != tabId).toList();
    String newActiveId = state.activeTabId;
    if (state.activeTabId == tabId) {
      final closedIndex = state.tabs.indexWhere((t) => t.id == tabId);
      final nextIndex = (closedIndex >= newTabs.length) ? newTabs.length - 1 : closedIndex;
      newActiveId = newTabs[nextIndex].id;
    }
    final orphanProfile = (closing.isPrivate &&
            !newTabs.any((t) => t.profileId == closing.profileId))
        ? closing.profileId
        : null;
    return _CloseTabOutcome(
      nextState: state.copyWith(tabs: newTabs, activeTabId: newActiveId),
      orphanPrivateProfileId: orphanProfile,
      closedSnapshot: !closing.isPrivate
          ? closing.copyWith(isLoading: false, progress: 0.0, clearError: true)
          : null,
    );
  }

  /// Aplica cambios parciales a una pestaña si el estado resultante difiere del actual.
  static ({BrowserTabState state, BrowserTabModel prev, BrowserTabModel next})? applyUpdate(
    BrowserTabState state,
    String tabId, {
    String? url, String? title, String? faviconUrl, bool? isLoading,
    double? progress, bool? canGoBack, bool? canGoForward, bool? isSecure,
    double? zoomLevel, bool? isGridView, bool? hasError, String? errorMessage,
    int? errorCode, String? profileId, bool? isRendererUnresponsive, bool clearError = false,
  }) {
    final index = state.tabs.indexWhere((t) => t.id == tabId);
    if (index < 0) return null;
    final current = state.tabs[index];
    final newUrl = url ?? current.url;
    final next = current.copyWith(
      url: newUrl,
      title: title ?? (url != null ? BrowserUrlResolver.extractHost(url) : current.title),
      faviconUrl: faviconUrl ?? current.faviconUrl,
      isLoading: isLoading ?? current.isLoading,
      progress: progress ?? current.progress,
      canGoBack: canGoBack ?? current.canGoBack,
      canGoForward: canGoForward ?? current.canGoForward,
      isSecure: isSecure ?? BrowserUrlResolver.isSecure(newUrl),
      zoomLevel: zoomLevel ?? current.zoomLevel,
      isGridView: isGridView ?? current.isGridView,
      hasError: hasError, errorMessage: errorMessage, errorCode: errorCode,
      profileId: profileId ?? current.profileId,
      isRendererUnresponsive: isRendererUnresponsive ?? current.isRendererUnresponsive,
      clearError: clearError,
    );
    if (current.hasSameFields(next)) return null;
    final updatedTabs = List<BrowserTabModel>.from(state.tabs);
    updatedTabs[index] = next;
    return (state: state.copyWith(tabs: updatedTabs), prev: current, next: next);
  }
}
