part of 'library_book_reader_screen.dart';

extension _LibraryBookReaderActions on _LibraryBookReaderScreenState {
  Future<void> _toggleTts() async {
    if (_tts.isSpeaking) {
      await _tts.stop();
      return;
    }
    if (widget.document.isPdf && !_settings.pdfReflowMode) {
      final map = await _pdfClient.readTextRange(
        widget.document.file.path,
        startPage: _currentPage,
        endPage: _currentPage,
      );
      _currentPageText = map[_currentPage] ?? '';
    }
    final paras = _splitParagraphs(_currentPageText);
    if (paras.isEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sin texto seleccionable en esta página para leer en voz alta.')),
      );
      return;
    }
    await _tts.startReading(
      paragraphs: paras,
      onPageCompleted: () async {
        if (!mounted || _currentPage >= _metadata.totalPages) return false;
        await _goToPage(_currentPage + 1);
        unawaited(_toggleTts());
        return true;
      },
    );
  }

  Future<Map<int, String>> _loadRangeForAi(int startPage, int endPage) async {
    if (widget.document.isPdf) {
      return _pdfClient.readTextRange(
        widget.document.file.path,
        startPage: startPage,
        endPage: endPage,
        withOcr: true,
      );
    }
    final out = <int, String>{};
    for (var p = startPage; p <= endPage; p++) {
      if (p < 1 || p > _metadata.totalPages) continue;
      if (_epub != null) out[p] = _epub!.readChapterText(p - 1);
      if (_pagedText != null) out[p] = _pagedText!.pages[p - 1];
    }
    return out;
  }

  void _toggleBookmark() {
    final marks = [..._record.bookmarks];
    if (marks.contains(_currentPage)) {
      marks.remove(_currentPage);
    } else {
      marks.add(_currentPage);
    }
    _applyRecord(_record.copyWith(bookmarks: marks));
    unawaited(_persistProgress());
  }

  Future<void> _promptSaveAnnotation(String quote) async {
    final noteCtrl = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Guardar cita y nota'),
        content: TextField(
          controller: noteCtrl,
          decoration: const InputDecoration(hintText: 'Nota opcional sobre este fragmento...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, noteCtrl.text.trim()), child: const Text('Guardar')),
        ],
      ),
    );
    noteCtrl.dispose();
    if (note == null) return;
    final entry = BookAnnotation(
      id: 'a_${DateTime.now().microsecondsSinceEpoch}',
      page: _currentPage,
      quote: quote,
      note: note,
      createdAtIso: DateTime.now().toIso8601String(),
    );
    _applyRecord(_record.copyWith(annotations: [..._record.annotations, entry]));
    await _persistProgress();
  }

  void _openAppearance() => BookReaderAppearanceSheet.show(
    context,
    settings: _settings,
    isPdf: widget.document.isPdf,
    onChanged: _updateSettings,
  );

  void _openStudyDrawer() => BookReaderStudyDrawer.show(
    context,
    palette: BookReaderPalette.of(_settings.theme),
    outline: _metadata.outline,
    record: _record,
    currentPage: _currentPage,
    onJumpToPage: _goToPage,
    onRemoveBookmark: (p) {
      final marks = [..._record.bookmarks]..remove(p);
      _applyRecord(_record.copyWith(bookmarks: marks));
      unawaited(_persistProgress());
    },
    onRemoveAnnotation: (id) {
      final notes = _record.annotations.where((a) => a.id != id).toList();
      _applyRecord(_record.copyWith(annotations: notes));
      unawaited(_persistProgress());
    },
    onExportNotes: () async {
      await LibraryBookReaderScreen.store.exportNotesToLibrary(
        bookTitle: _metadata.title,
        record: _record,
        category: widget.document.category,
      );
      widget.onBookSaved?.call();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Apuntes .md guardados en Biblioteca')),
        );
      }
    },
    onSearch: (q) async {
      if (widget.document.isPdf) return _pdfClient.search(widget.document.file.path, q);
      if (_epub != null) return _epub!.searchAll(q);
      return _pagedText?.searchAll(q) ?? const [];
    },
  );

  void _openAiSheet() => BookReaderAiSheet.show(
    context,
    palette: BookReaderPalette.of(_settings.theme),
    bookTitle: _metadata.title,
    currentPage: _currentPage,
    totalPages: _metadata.totalPages,
    loadRange: _loadRangeForAi,
    onSaveNote: (quote, note) async {
      final entry = BookAnnotation(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        page: _currentPage,
        quote: quote,
        note: note,
        createdAtIso: DateTime.now().toIso8601String(),
      );
      _applyRecord(_record.copyWith(annotations: [..._record.annotations, entry]));
      await _persistProgress();
    },
  );
}
