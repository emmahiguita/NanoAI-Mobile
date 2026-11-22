part of 'browser_service_inspector_sheet.dart';

// browser_devtools_tabs.part.dart — Pestañas DOM/HTML, Storage y Consola JS del Inspector.
//
// QUÉ HACE:
// Renderiza las pestañas de filtros, código fuente HTML/DOM con buscador, Storage
// (`document.cookie`, `localStorage`, `sessionStorage`) y consola JS interactiva.
//
// CÓMO FUNCIONA:
// Extiende [_BrowserServiceInspectorSheetState] consumiendo [BrowserServiceSnapshot].
//
// POR QUÉ:
// Mantiene `browser_service_inspector_sheet.dart` por debajo de 200 líneas (SRP).

extension _BrowserDevToolsTabs on _BrowserServiceInspectorSheetState {
  Widget _buildFilterChips(BrowserServiceSnapshot? snap) {
    final chips = [
      ('all', 'Red (${snap?.resources.length ?? 0})'),
      ('api', 'APIs'),
      ('dom', 'DOM / HTML'),
      ('storage', 'Storage'),
      ('console', 'Consola (${snap?.consoleLogs.length ?? 0})'),
      ('sw', 'Workers (${snap?.serviceWorkers.length ?? 0})'),
      ('alerts', 'Trackers'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final c in chips) ...[
            ChoiceChip(
              label: Text(c.$2),
              selected: _filter == c.$1,
              onSelected: (_) => setState(() => _filter = c.$1),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }

  Widget _buildDomTab(BrowserServiceSnapshot? snap) {
    final rawHtml = snap?.htmlSource ?? '';
    final displayed = _domQuery.isEmpty
        ? rawHtml
        : rawHtml
            .split('\n')
            .where((l) => l.toLowerCase().contains(_domQuery.toLowerCase()))
            .join('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _domSearchCtrl,
                decoration: const InputDecoration(
                  hintText: 'Filtrar etiquetas o texto en DOM...',
                  isDense: true,
                  prefixIcon: Icon(Icons.search_rounded, size: 18),
                ),
                onChanged: (v) => setState(() => _domQuery = v.trim()),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Copiar HTML',
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: rawHtml.isEmpty
                  ? null
                  : () {
                      Clipboard.setData(ClipboardData(text: rawHtml));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('HTML copiado al portapapeles')),
                      );
                    },
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Nodos DOM: ${snap?.domElementsCount ?? 0} · ${rawHtml.length} chars',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 6),
        Expanded(
          child: SingleChildScrollView(
            child: SelectableText(
              displayed.isEmpty ? '(Sin coincidencias en DOM)' : displayed,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5, height: 1.35),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStorageTab(BrowserServiceSnapshot? snap) {
    final cookies = snap?.cookies ?? '';
    final ls = snap?.localStorage ?? const {};
    final ss = snap?.sessionStorage ?? const {};
    return ListView(
      children: [
        ListTile(
          dense: true,
          title: const Text('document.cookie', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: SelectableText(cookies.isEmpty ? '(Sin cookies accesibles por JS)' : cookies),
        ),
        const Divider(),
        ListTile(
          dense: true,
          title: Text('localStorage (${ls.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        for (final e in ls.entries)
          ListTile(
            dense: true,
            title: Text(e.key, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            subtitle: SelectableText(e.value, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
          ),
        const Divider(),
        ListTile(
          dense: true,
          title: Text('sessionStorage (${ss.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        for (final e in ss.entries)
          ListTile(
            dense: true,
            title: Text(e.key, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            subtitle: SelectableText(e.value, style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
          ),
      ],
    );
  }

  Widget _buildConsoleTab(BrowserServiceSnapshot? snap) {
    final logs = snap?.consoleLogs ?? const [];
    return Column(
      children: [
        Expanded(
          child: _buildTextList(
            logs,
            'Sin registros en consola todavía. Ejecuta JS abajo o recarga la página.',
            Icons.terminal_rounded,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _jsCtrl,
          decoration: InputDecoration(
            hintText: 'Ejecutar JS en vivo (ej. document.title)',
            isDense: true,
            suffixIcon: IconButton(
              icon: const Icon(Icons.play_arrow_rounded),
              onPressed: _evalJs,
            ),
          ),
          onSubmitted: (_) => _evalJs(),
        ),
      ],
    );
  }

  Widget _buildTextList(List<String> items, String emptyText, IconData icon) {
    if (items.isEmpty) return Center(child: Text(emptyText, textAlign: TextAlign.center));
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (_, i) => ListTile(
        dense: true,
        leading: Icon(icon, size: 17),
        title: SelectableText(
          items[i],
          style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
        ),
      ),
    );
  }
}
