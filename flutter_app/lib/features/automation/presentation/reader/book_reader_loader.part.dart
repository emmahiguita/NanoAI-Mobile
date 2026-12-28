part of 'library_book_reader_screen.dart';

/// Carga paginada, salto de página y persistencia de progreso para [LibraryBookReaderScreen].
extension _LibraryBookReaderLoader on _LibraryBookReaderScreenState {
  Future<void> _initBook() async {
    try {
      final path = widget.document.file.path;
      final settings = await LibraryBookReaderScreen.store.loadSettings();
      final saved = await LibraryBookReaderScreen.store.loadBook(path);
      BookMetadata meta;

      if (widget.document.isPdf) {
        meta = await _pdfClient.loadMetadata(path, widget.document.name);
      } else if (widget.document.isEpub) {
        _epub = await EpubBookDocument.open(widget.document.file, widget.document.name);
        meta = _epub!.metadata;
      } else {
        _pagedText = await PagedTextBookDocument.open(widget.document.file, widget.document.name);
        meta = _pagedText!.metadata;
      }

      if (!mounted) return;
      _settings = settings;
      _metadata = meta;
      _record = saved.copyWith(totalPages: meta.totalPages);
      _currentPage = saved.lastPage.clamp(1, meta.totalPages);
      _setInitDone(null);
      await _loadCurrentPage();
    } on Object {
      if (mounted) _setInitDone('No se pudo abrir este libro.');
    }
  }

  Future<void> _loadCurrentPage() async {
    if (!mounted) return;
    _setPageLoading(true);
    final page = _currentPage;
    try {
      if (widget.document.isPdf && !_settings.pdfReflowMode) {
        final w = (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(720, 1600);
        final img = await _pdfClient.renderPage(widget.document.file.path, page - 1, widthPx: w);
        if (mounted && _currentPage == page) {
          _currentPdfBytes = img;
          _zoomCtrl.value = Matrix4.identity();
        }
        if (page < _metadata.totalPages) {
          unawaited(_pdfClient.renderPage(widget.document.file.path, page, widthPx: w));
        }
      } else if (widget.document.isPdf && _settings.pdfReflowMode) {
        final map = await _pdfClient.readTextRange(widget.document.file.path, startPage: page, endPage: page);
        if (mounted && _currentPage == page) _currentPageText = map[page] ?? '';
      } else if (_epub != null) {
        final txt = _epub!.readChapterText(page - 1);
        if (mounted && _currentPage == page) _currentPageText = txt;
      } else if (_pagedText != null) {
        final txt = _pagedText!.pages[(page - 1).clamp(0, _pagedText!.pages.length - 1)];
        if (mounted && _currentPage == page) _currentPageText = txt;
      }
    } finally {
      if (mounted) {
        _setPageLoading(false);
        if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
      }
    }
  }

  Future<void> _goToPage(int target) async {
    final next = target.clamp(1, _metadata.totalPages);
    if (next == _currentPage) return;
    await _tts.stop();
    _setCurrentPage(next);
    unawaited(_persistProgress());
    await _loadCurrentPage();
  }

  Future<void> _persistProgress() {
    _record = _record.copyWith(lastPage: _currentPage, totalPages: _metadata.totalPages);
    return LibraryBookReaderScreen.store.saveBook(widget.document.file.path, _record);
  }

  void _updateSettings(BookReadingSettings next) {
    final changedReflow = next.pdfReflowMode != _settings.pdfReflowMode;
    _setSettings(next);
    unawaited(LibraryBookReaderScreen.store.saveSettings(next));
    if (changedReflow) unawaited(_loadCurrentPage());
  }
}
