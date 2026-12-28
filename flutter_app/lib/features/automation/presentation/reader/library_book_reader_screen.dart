import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../domain/reader/book_reader_models.dart';
import '../../engine/business/business_document_library.dart';
import '../../engine/reader/book_pdf_channel_client.dart';
import '../../engine/reader/book_study_store.dart';
import '../../engine/reader/epub_book_parser.dart';
import '../../engine/reader/paged_text_book_loader.dart';
import 'book_reader_ai_sheet.dart';
import 'book_reader_appearance_sheet.dart';
import 'book_reader_markdown_formatter.dart';
import 'book_reader_study_drawer.dart';
import 'book_reader_theme_palette.dart';
import 'book_reader_tts_controller.dart';

part 'book_reader_viewport.part.dart';
part 'book_reader_bars.part.dart';
part 'book_reader_actions.part.dart';
part 'book_reader_loader.part.dart';

/// Lector inmersivo de libros completos para Biblioteca (PDF, EPUB, TXT, MD, DOCX).
///
/// **QUÉ HACE:**
/// Abre cualquier libro completo sin truncar a 512 KB ni limitar a 15 páginas:
/// paginación en demanda, Modo Reflow para PDF, temas Claro/Sepia/Oscuro/AMOLED,
/// marcadores, citas/notas exportables, búsqueda integral, TTS y Estudio IA (< 130 líneas).
class LibraryBookReaderScreen extends StatefulWidget {
  const LibraryBookReaderScreen({super.key, required this.document, this.onBookSaved});

  static const store = BookStudyStore();
  final BusinessDocument document;
  final VoidCallback? onBookSaved;

  static Future<void> show(
    BuildContext context, {
    required BusinessDocument document,
    VoidCallback? onBookSaved,
  }) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => LibraryBookReaderScreen(document: document, onBookSaved: onBookSaved),
    ),
  );

  @override
  State<LibraryBookReaderScreen> createState() => _LibraryBookReaderScreenState();
}

class _LibraryBookReaderScreenState extends State<LibraryBookReaderScreen> with WidgetsBindingObserver {
  final _pdfClient = BookPdfChannelClient();
  final _tts = BookReaderTtsController();
  final _scrollCtrl = ScrollController();
  final _zoomCtrl = TransformationController();

  EpubBookDocument? _epub;
  PagedTextBookDocument? _pagedText;
  BookMetadata _metadata = const BookMetadata(title: 'Libro', totalPages: 1);
  BookReadingSettings _settings = const BookReadingSettings();
  BookStudyRecord _record = const BookStudyRecord();

  int _currentPage = 1;
  bool _initializing = true;
  bool _pageLoading = false;
  bool _barsVisible = true;
  String? _loadError;
  Uint8List? _currentPdfBytes;
  String _currentPageText = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initBook();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      unawaited(_persistProgress());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_persistProgress());
    _tts.dispose();
    _pdfClient.dispose();
    _scrollCtrl.dispose();
    _zoomCtrl.dispose();
    super.dispose();
  }

  void _applyRecord(BookStudyRecord next) {
    if (mounted) setState(() => _record = next);
  }

  void _setInitDone(String? err) {
    if (mounted) setState(() { _initializing = false; _loadError = err; });
  }

  void _setPageLoading(bool v) {
    if (mounted) setState(() => _pageLoading = v);
  }

  void _setCurrentPage(int v) => setState(() => _currentPage = v);

  void _setSettings(BookReadingSettings next) => setState(() => _settings = next);

  List<String> _splitParagraphs(String raw) =>
      raw.split(RegExp(r'\r?\n\s*\r?\n')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  String _currentChapterLabel() {
    var match = '';
    for (final e in _metadata.outline) {
      if (e.page <= _currentPage) match = e.title;
    }
    return match;
  }

  @override
  Widget build(BuildContext context) {
    final p = BookReaderPalette.of(_settings.theme);
    final bookmarked = _record.bookmarks.contains(_currentPage);
    return Scaffold(
      backgroundColor: p.background,
      body: _initializing
          ? Center(child: CircularProgressIndicator(color: p.accent))
          : _loadError != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_loadError!, style: TextStyle(color: p.ink)),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Volver')),
                ],
              ),
            )
          : Stack(
              children: [
                Positioned.fill(child: _buildViewport(p)),
                if (_barsVisible) ...[
                  Positioned(top: 0, left: 0, right: 0, child: _buildTopBar(p, bookmarked)),
                  Positioned(bottom: 0, left: 0, right: 0, child: _buildBottomBar(p)),
                ],
              ],
            ),
    );
  }
}
