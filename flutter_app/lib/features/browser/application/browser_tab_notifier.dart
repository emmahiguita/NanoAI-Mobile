import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/browser_tab_model.dart';
import '../domain/browser_url_resolver.dart';
import '../infrastructure/browser_profile_manager.dart';

/// Estado y notificador reactivo de pestañas de Nano Browser (incluye perfiles aislados).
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

class BrowserTabNotifier extends StateNotifier<BrowserTabState> {
  static int _counter = 1;
  static String _generateId() => 'tab_${DateTime.now().microsecondsSinceEpoch}_${_counter++}';

  BrowserTabNotifier([BrowserTabState? initialState])
      : super(
          initialState ??
              const BrowserTabState(
                tabs: [
                  BrowserTabModel(id: 'tab_google', url: 'https://www.google.com', title: 'Google'),
                  BrowserTabModel(id: 'tab_youtube', url: 'https://m.youtube.com', title: 'YouTube'),
                  BrowserTabModel(id: 'tab_deepseek', url: 'https://chat.deepseek.com', title: 'DeepSeek'),
                  BrowserTabModel(id: 'tab_chatgpt', url: 'https://chat.openai.com', title: 'ChatGPT'),
                  BrowserTabModel(id: 'tab_wikipedia', url: 'https://es.wikipedia.org', title: 'Wikipedia'),
                ],
                activeTabId: 'tab_google',
              ),
        );

  /// Crea una pestaña estándar o vinculada al perfil aislado indicado.
  String addTab({
    String? initialUrl,
    String profileId = BrowserProfileManager.defaultProfile,
  }) {
    final newId = _generateId();
    final url = BrowserUrlResolver.resolveUrl(initialUrl ?? BrowserUrlResolver.homePageUrl);
    final newTab = BrowserTabModel(
      id: newId,
      url: url,
      title: BrowserUrlResolver.extractHost(url),
      profileId: profileId,
    );
    state = state.copyWith(tabs: [...state.tabs, newTab], activeTabId: newId);
    return newId;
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
    if (oldIndex < 0 || oldIndex >= state.tabs.length) return;
    if (newIndex < 0 || newIndex > state.tabs.length) return;
    if (oldIndex < newIndex) newIndex -= 1;
    final updatedTabs = List<BrowserTabModel>.from(state.tabs);
    final item = updatedTabs.removeAt(oldIndex);
    updatedTabs.insert(newIndex, item);
    state = state.copyWith(tabs: updatedTabs);
  }

  /// Cierra la pestaña y, si usaba un perfil privado efímero, destruye sus datos aislados.
  void closeTab(String tabId) {
    final closing = state.tabs.where((t) => t.id == tabId).firstOrNull;
    if (state.tabs.length <= 1) {
      final current = state.activeTab;
      if (current.hasIsolatedProfile) {
        final home = BrowserTabModel(
          id: _generateId(),
          url: BrowserUrlResolver.homePageUrl,
          title: 'Inicio - Google',
        );
        state = BrowserTabState(tabs: [home], activeTabId: home.id);
        if (current.isPrivate) {
          unawaited(BrowserProfileManager.instance.destroyProfile(current.profileId));
        }
        return;
      }
      updateTabById(
        current.id,
        url: BrowserUrlResolver.homePageUrl,
        title: 'Inicio - Google',
        progress: 0.0,
        isLoading: false,
        canGoBack: false,
        canGoForward: false,
        isRendererUnresponsive: false,
        profileId: BrowserProfileManager.defaultProfile,
        clearError: true,
      );
      return;
    }
    final newTabs = state.tabs.where((t) => t.id != tabId).toList();
    String newActiveId = state.activeTabId;
    if (state.activeTabId == tabId) {
      final closedIndex = state.tabs.indexWhere((t) => t.id == tabId);
      final nextIndex = (closedIndex >= newTabs.length) ? newTabs.length - 1 : closedIndex;
      newActiveId = newTabs[nextIndex].id;
    }
    state = state.copyWith(tabs: newTabs, activeTabId: newActiveId);
    if (closing != null &&
        closing.isPrivate &&
        !newTabs.any((t) => t.profileId == closing.profileId)) {
      unawaited(BrowserProfileManager.instance.destroyProfile(closing.profileId));
    }
  }

  void selectTab(String tabId) {
    if (state.tabs.any((t) => t.id == tabId)) {
      state = state.copyWith(activeTabId: tabId);
    }
  }

  void updateActiveTab({
    String? url, String? title, String? faviconUrl, bool? isLoading,
    double? progress, bool? canGoBack, bool? canGoForward, bool? isSecure, double? zoomLevel,
    bool? hasError, String? errorMessage, int? errorCode,
    String? profileId, bool? isRendererUnresponsive, bool clearError = false,
  }) => updateTabById(
    state.activeTabId,
    url: url, title: title, faviconUrl: faviconUrl, isLoading: isLoading,
    progress: progress, canGoBack: canGoBack, canGoForward: canGoForward,
    isSecure: isSecure, zoomLevel: zoomLevel, hasError: hasError,
    errorMessage: errorMessage, errorCode: errorCode, profileId: profileId,
    isRendererUnresponsive: isRendererUnresponsive, clearError: clearError,
  );

  void updateTabById(
    String tabId, {
    String? url, String? title, String? faviconUrl, bool? isLoading,
    double? progress, bool? canGoBack, bool? canGoForward, bool? isSecure, double? zoomLevel,
    bool? hasError, String? errorMessage, int? errorCode,
    String? profileId, bool? isRendererUnresponsive, bool clearError = false,
  }) {
    final updatedTabs = state.tabs.map((t) {
      if (t.id != tabId) return t;
      final newUrl = url ?? t.url;
      return t.copyWith(
        url: newUrl,
        title: title ?? (url != null ? BrowserUrlResolver.extractHost(url) : t.title),
        faviconUrl: faviconUrl ?? t.faviconUrl,
        isLoading: isLoading ?? t.isLoading,
        progress: progress ?? t.progress,
        canGoBack: canGoBack ?? t.canGoBack,
        canGoForward: canGoForward ?? t.canGoForward,
        isSecure: isSecure ?? BrowserUrlResolver.isSecure(newUrl),
        zoomLevel: zoomLevel ?? t.zoomLevel,
        hasError: hasError,
        errorMessage: errorMessage,
        errorCode: errorCode,
        profileId: profileId ?? t.profileId,
        isRendererUnresponsive: isRendererUnresponsive ?? t.isRendererUnresponsive,
        clearError: clearError,
      );
    }).toList();
    state = state.copyWith(tabs: updatedTabs);
  }
}

final browserTabProvider =
    StateNotifierProvider<BrowserTabNotifier, BrowserTabState>(
      (ref) => BrowserTabNotifier(),
    );
