part of 'library_book_reader_screen.dart';

extension _LibraryBookReaderBars on _LibraryBookReaderScreenState {
  Widget _buildTopBar(BookReaderPalette p, bool bookmarked) {
    final chapter = _currentChapterLabel();
    return SafeArea(
      bottom: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: p.barSurface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.inkMuted.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Volver',
              icon: Icon(CupertinoIcons.back, color: p.ink, size: 20),
              onPressed: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _metadata.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.ink, fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  if (chapter.isNotEmpty)
                    Text(
                      chapter,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.inkMuted, fontSize: 11),
                    ),
                ],
              ),
            ),
            ListenableBuilder(
              listenable: _tts,
              builder: (_, _) => IconButton(
                tooltip: _tts.isSpeaking ? 'Detener lectura en voz' : 'Escuchar libro (TTS)',
                icon: Icon(
                  _tts.isSpeaking ? CupertinoIcons.stop_circle_fill : CupertinoIcons.speaker_2,
                  color: _tts.isSpeaking ? p.accent : p.ink,
                  size: 19,
                ),
                onPressed: _toggleTts,
              ),
            ),
            IconButton(
              tooltip: 'Analizar o preguntar con IA',
              icon: Icon(CupertinoIcons.sparkles, color: p.accent, size: 19),
              onPressed: _openAiSheet,
            ),
            IconButton(
              tooltip: bookmarked ? 'Quitar marcador' : 'Marcar página',
              icon: Icon(
                bookmarked ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark,
                color: bookmarked ? p.accent : p.ink,
                size: 19,
              ),
              onPressed: _toggleBookmark,
            ),
            IconButton(
              tooltip: 'Índice, marcadores, notas y búsqueda',
              icon: Icon(CupertinoIcons.list_bullet, color: p.ink, size: 19),
              onPressed: _openStudyDrawer,
            ),
            IconButton(
              tooltip: 'Apariencia y tipografía (Aa)',
              icon: Text(
                'Aa',
                style: TextStyle(color: p.ink, fontWeight: FontWeight.w700, fontSize: 14),
              ),
              onPressed: _openAppearance,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(BookReaderPalette p) {
    final total = _metadata.totalPages.clamp(1, 999999);
    final pct = total <= 1 ? 100 : ((_currentPage / total) * 100).round().clamp(0, 100);
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        decoration: BoxDecoration(
          color: p.barSurface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.inkMuted.withValues(alpha: 0.18)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Página anterior',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(CupertinoIcons.chevron_left, color: p.ink, size: 18),
                  onPressed: _currentPage > 1 ? () => _goToPage(_currentPage - 1) : null,
                ),
                Expanded(
                  child: total > 1
                      ? Slider(
                          value: _currentPage.toDouble().clamp(1, total.toDouble()),
                          min: 1,
                          max: total.toDouble(),
                          activeColor: p.accent,
                          onChanged: (v) => _goToPage(v.round()),
                        )
                      : LinearProgressIndicator(value: 1, color: p.accent),
                ),
                IconButton(
                  tooltip: 'Página siguiente',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(CupertinoIcons.chevron_right, color: p.ink, size: 18),
                  onPressed: _currentPage < total ? () => _goToPage(_currentPage + 1) : null,
                ),
              ],
            ),
            Text(
              'Pág. $_currentPage de $total · $pct%',
              style: TextStyle(color: p.inkMuted, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
