part of 'book_reader_study_drawer.dart';

extension _BookStudyTabs on _BookReaderStudyDrawerState {
  Widget _buildOutline(BookReaderPalette p) {
    if (widget.outline.isEmpty) {
      return Center(
        child: Text(
          'Este documento no incluye capítulos en índice.',
          style: TextStyle(color: p.inkMuted),
        ),
      );
    }
    return ListView.builder(
      itemCount: widget.outline.length,
      itemBuilder: (context, i) {
        final item = widget.outline[i];
        return ListTile(
          contentPadding: EdgeInsets.only(left: 16.0 + item.level * 14, right: 16),
          title: Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.ink, fontSize: 13.5),
          ),
          trailing: Text('Pág. ${item.page}', style: TextStyle(color: p.inkMuted, fontSize: 12)),
          onTap: () {
            Navigator.pop(context);
            widget.onJumpToPage(item.page);
          },
        );
      },
    );
  }

  Widget _buildBookmarks(BookReaderPalette p) {
    if (widget.record.bookmarks.isEmpty) {
      return Center(
        child: Text(
          'Toca el marcador en la esquina superior para guardar esta página.',
          textAlign: TextAlign.center,
          style: TextStyle(color: p.inkMuted),
        ),
      );
    }
    final sorted = [...widget.record.bookmarks]..sort();
    return ListView.builder(
      itemCount: sorted.length,
      itemBuilder: (context, i) {
        final page = sorted[i];
        return ListTile(
          leading: Icon(CupertinoIcons.bookmark_fill, color: p.accent, size: 18),
          title: Text('Página $page', style: TextStyle(color: p.ink, fontSize: 14)),
          trailing: IconButton(
            icon: Icon(CupertinoIcons.trash, size: 17, color: p.inkMuted),
            onPressed: () {
              widget.onRemoveBookmark(page);
              Navigator.pop(context);
            },
          ),
          onTap: () {
            Navigator.pop(context);
            widget.onJumpToPage(page);
          },
        );
      },
    );
  }

  Widget _buildAnnotations(BookReaderPalette p) {
    final notes = widget.record.annotations;
    return Column(
      children: [
        if (notes.isNotEmpty || widget.record.bookmarks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  await widget.onExportNotes();
                },
                icon: Icon(CupertinoIcons.doc_text, size: 15, color: p.accent),
                label: Text('Exportar apuntes (.md)', style: TextStyle(color: p.ink)),
              ),
            ),
          ),
        Expanded(
          child: notes.isEmpty
              ? Center(
                  child: Text(
                    'Selecciona texto en lectura fluida para subrayar o guardar notas.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.inkMuted),
                  ),
                )
              : ListView.builder(
                  itemCount: notes.length,
                  itemBuilder: (context, i) {
                    final a = notes[i];
                    return ListTile(
                      title: Text(
                        'Pág. ${a.page}: "${a.quote}"',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.ink, fontSize: 13),
                      ),
                      subtitle: a.note.isNotEmpty
                          ? Text(a.note, style: TextStyle(color: p.inkMuted, fontSize: 12))
                          : null,
                      trailing: IconButton(
                        icon: Icon(CupertinoIcons.trash, size: 17, color: p.inkMuted),
                        onPressed: () {
                          widget.onRemoveAnnotation(a.id);
                          Navigator.pop(context);
                        },
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        widget.onJumpToPage(a.page);
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSearch(BookReaderPalette p) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                style: TextStyle(color: p.ink, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Buscar término o frase en todo el libro...',
                  hintStyle: TextStyle(color: p.inkMuted),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => _runSearch(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: _searching
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.search_rounded, color: p.accent),
              onPressed: _runSearch,
            ),
          ],
        ),
      ),
      Expanded(
        child: _hits.isEmpty
            ? Center(
                child: Text(
                  _searching ? 'Buscando en páginas...' : 'Sin coincidencias todavía.',
                  style: TextStyle(color: p.inkMuted),
                ),
              )
            : ListView.builder(
                itemCount: _hits.length,
                itemBuilder: (context, i) {
                  final hit = _hits[i];
                  return ListTile(
                    title: Text(
                      'Página ${hit.page}',
                      style: TextStyle(color: p.accent, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    subtitle: Text(
                      hit.snippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.ink, fontSize: 12.5),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      widget.onJumpToPage(hit.page);
                    },
                  );
                },
              ),
      ),
    ],
  );
}
