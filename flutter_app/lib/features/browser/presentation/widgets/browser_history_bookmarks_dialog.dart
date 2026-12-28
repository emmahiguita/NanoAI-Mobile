// QUÉ: Modal para gestionar Marcadores y Registro de Historial de Navegación.
// CÓMO: Presenta pestañas para navegar y administrar marcadores e historial.
// POR QUÉ: Permite recuperar enlaces guardados y visitas pasadas sin fricción (< 120 líneas).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';
import 'package:nanoai/features/browser/application/browser_history_notifier.dart';
import 'browser_history_tab_views.dart';
import 'browser_floating_panel.dart';
import 'browser_youtube_music_history_view.dart';

class BrowserHistoryBookmarksDialog extends ConsumerStatefulWidget {
  final int initialTabIndex;
  final ValueChanged<String> onSelectUrl;

  const BrowserHistoryBookmarksDialog({
    super.key,
    this.initialTabIndex = 0,
    required this.onSelectUrl,
  });

  /// Navega desde la pestaña original después de cerrar el panel.
  static Future<void> show({
    required BuildContext context,
    int initialTabIndex = 0,
    required ValueChanged<String> onSelectUrl,
  }) async {
    final url = await showBrowserFloatingPanel<String>(
      context: context,
      builder: (panel) => BrowserHistoryBookmarksDialog(
        initialTabIndex: initialTabIndex,
        onSelectUrl: (url) {
          if (ModalRoute.of(panel)?.isCurrent == true) {
            Navigator.of(panel).pop(url);
          }
        },
      ),
    );
    if (context.mounted && url != null) onSelectUrl(url);
  }

  @override
  ConsumerState<BrowserHistoryBookmarksDialog> createState() =>
      _BrowserHistoryBookmarksDialogState();
}

class _BrowserHistoryBookmarksDialogState
    extends ConsumerState<BrowserHistoryBookmarksDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  /// Acota cabecera y pestañas para mantener desplazable la lista.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(browserHistoryProvider);
    final notifier = ref.read(browserHistoryProvider.notifier);
    return NanoViewportColumn(
      header: Column(
        children: [
          const BrowserFloatingHeader(title: 'Historial y marcadores'),
          TabBar(
            controller: _tabCtrl,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            tabs: const [
              Tab(text: 'Marcadores'),
              Tab(text: 'Historial'),
              Tab(text: 'Música'),
            ],
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          BrowserBookmarksView(
            bookmarks: state.bookmarks,
            isDark: isDark,
            onSelectUrl: widget.onSelectUrl,
            onDeleteBookmark: (url) => notifier.removeBookmark(url),
          ),
          BrowserHistoryView(
            history: state.history,
            onSelectUrl: widget.onSelectUrl,
            onClearHistory: () => notifier.clearHistory(),
          ),
          BrowserYouTubeMusicHistoryView(
            history: state.history,
            onSelectUrl: widget.onSelectUrl,
          ),
        ],
      ),
    );
  }
}
