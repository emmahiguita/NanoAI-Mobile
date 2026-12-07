part of 'browser_tab_notifier.dart';

// browser_tab_storage.dart — Persistencia de pestañas abiertas (excluyendo privadas efímeras).
//
// QUÉ HACE:
// Serializa y restaura en `SharedPreferences` (`nano_browser_tabs_state_v1`) las pestañas
// estándar y de agente (`url`, `title`, `faviconUrl`, `zoomLevel`, `isGridView`, `profileId`
// y `activeTabId`), excluyendo estrictamente pestañas privadas (`private-*`).
//
// CÓMO FUNCIONA:
// Compara solo campos durables (`hasDurableChange`) para ignorar eventos transitorios
// de carga/progreso y fusiona pestañas abiertas durante el arranque asíncrono.
//
// POR QUÉ EXISTE:
// Conserva las pestañas del usuario entre sesiones respetando privacidad y `< 200` líneas (SRP).
abstract final class _BrowserTabStorage {
  static const storageKey = 'nano_browser_tabs_state_v1';
  static const maxPersistedTabs = 40;

  static const BrowserTabState defaultInitialState = BrowserTabState(
    tabs: [
      BrowserTabModel(id: 'tab_google', url: 'https://www.google.com', title: 'Google'),
      BrowserTabModel(id: 'tab_youtube', url: 'https://m.youtube.com', title: 'YouTube'),
      BrowserTabModel(id: 'tab_deepseek', url: 'https://chat.deepseek.com', title: 'DeepSeek'),
      BrowserTabModel(id: 'tab_chatgpt', url: 'https://chat.openai.com', title: 'ChatGPT'),
      BrowserTabModel(id: 'tab_wikipedia', url: 'https://es.wikipedia.org', title: 'Wikipedia'),
    ],
    activeTabId: 'tab_google',
  );

  static final Set<String> _starterIds = {
    for (final t in defaultInitialState.tabs) t.id,
  };

  /// Determina si cambió algún atributo persistible (ignorando `progress` e `isLoading`).
  static bool hasDurableChange(BrowserTabModel a, BrowserTabModel b) =>
      a.id != b.id ||
      a.url != b.url ||
      a.title != b.title ||
      a.faviconUrl != b.faviconUrl ||
      a.isSecure != b.isSecure ||
      a.zoomLevel != b.zoomLevel ||
      a.isGridView != b.isGridView ||
      a.profileId != b.profileId;

  /// Restaura pestañas guardadas fusionando cualquier pestaña nueva creada en el arranque.
  static BrowserTabState? restore(
    SharedPreferences prefs,
    BrowserTabState current,
  ) {
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final rawTabs = decoded['tabs'];
      if (rawTabs is! List) return null;

      final restoredTabs = <BrowserTabModel>[];
      final seenIds = <String>{};
      for (final item in rawTabs.whereType<Map>()) {
        final id = (item['id'] ?? '').toString().trim();
        final url = (item['url'] ?? '').toString().trim();
        final profileId = (item['profileId'] ?? BrowserProfileManager.defaultProfile).toString();
        if (id.isEmpty || url.isEmpty || profileId.startsWith(BrowserProfileManager.privatePrefix)) {
          continue;
        }
        if (!seenIds.add(id)) continue;
        restoredTabs.add(
          BrowserTabModel(
            id: id,
            url: url,
            title: (item['title'] ?? BrowserUrlResolver.extractHost(url)).toString(),
            faviconUrl: item['faviconUrl']?.toString(),
            isSecure: item['isSecure'] as bool? ?? BrowserUrlResolver.isSecure(url),
            zoomLevel: ((item['zoomLevel'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 3.0),
            isGridView: item['isGridView'] == true,
            profileId: profileId,
          ),
        );
      }
      if (restoredTabs.isEmpty) return null;

      // Conserva pestañas abiertas por deep-link (?url=...) durante los primeros ms de arranque.
      final addedEarly = current.tabs
          .where((t) => !_starterIds.contains(t.id) && seenIds.add(t.id))
          .toList();
      final merged = [...restoredTabs, ...addedEarly];
      final savedActive = (decoded['activeTabId'] ?? '').toString();
      final earlyActiveAdded = addedEarly.any((t) => t.id == current.activeTabId);
      final nextActive = earlyActiveAdded
          ? current.activeTabId
          : (merged.any((t) => t.id == savedActive) ? savedActive : merged.first.id);
      return BrowserTabState(tabs: merged, activeTabId: nextActive);
    } catch (_) {
      return null;
    }
  }

  /// Escribe únicamente pestañas no privadas en `SharedPreferences`.
  static Future<void> write(
    Future<SharedPreferences> prefsFuture,
    BrowserTabState state,
  ) async {
    final persistable = state.tabs
        .where((t) => !t.isPrivate)
        .take(maxPersistedTabs)
        .toList(growable: false);
    if (persistable.isEmpty) {
      final prefs = await prefsFuture;
      await prefs.remove(storageKey);
      return;
    }
    final activeId = persistable.any((t) => t.id == state.activeTabId)
        ? state.activeTabId
        : persistable.first.id;
    final payload = {
      'activeTabId': activeId,
      'tabs': [
        for (final t in persistable)
          {
            'id': t.id,
            'url': t.url,
            'title': t.title,
            if (t.faviconUrl != null) 'faviconUrl': t.faviconUrl,
            'isSecure': t.isSecure,
            'zoomLevel': t.zoomLevel,
            'isGridView': t.isGridView,
            'profileId': t.profileId,
          },
      ],
    };
    final prefs = await prefsFuture;
    await prefs.setString(storageKey, jsonEncode(payload));
  }

  /// Purga en ProfileStore cualquier perfil privado efímero que no pertenezca a pestañas activas.
  static Future<void> sweepOrphanProfiles(BrowserTabState state) {
    final activePrivate = state.tabs
        .where((t) => t.isPrivate)
        .map((t) => t.profileId)
        .toSet();
    return BrowserProfileManager.instance.sweepOrphanPrivateProfiles(
      activePrivateIds: activePrivate,
    );
  }
}
