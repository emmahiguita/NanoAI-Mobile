import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../domain/reader/book_reader_models.dart';
import 'book_reader_theme_palette.dart';

part 'book_reader_study_tabs.part.dart';

/// Hoja de estudio completo: Índice TOC, Marcadores, Notas/Subrayados y Búsqueda en el libro.
///
/// **QUÉ HACE:**
/// Centraliza navegación estructural, gestión de citas/marcadores y búsqueda incremental
/// en un panel modal modular adaptado a la paleta activa de lectura (< 130 líneas).
class BookReaderStudyDrawer extends StatefulWidget {
  const BookReaderStudyDrawer({
    super.key,
    required this.palette,
    required this.outline,
    required this.record,
    required this.currentPage,
    required this.onJumpToPage,
    required this.onRemoveBookmark,
    required this.onRemoveAnnotation,
    required this.onExportNotes,
    required this.onSearch,
  });

  final BookReaderPalette palette;
  final List<BookTocEntry> outline;
  final BookStudyRecord record;
  final int currentPage;
  final ValueChanged<int> onJumpToPage;
  final ValueChanged<int> onRemoveBookmark;
  final ValueChanged<String> onRemoveAnnotation;
  final Future<void> Function() onExportNotes;
  final Future<List<BookSearchHit>> Function(String query) onSearch;

  static Future<void> show(
    BuildContext context, {
    required BookReaderPalette palette,
    required List<BookTocEntry> outline,
    required BookStudyRecord record,
    required int currentPage,
    required ValueChanged<int> onJumpToPage,
    required ValueChanged<int> onRemoveBookmark,
    required ValueChanged<String> onRemoveAnnotation,
    required Future<void> Function() onExportNotes,
    required Future<List<BookSearchHit>> Function(String query) onSearch,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BookReaderStudyDrawer(
      palette: palette,
      outline: outline,
      record: record,
      currentPage: currentPage,
      onJumpToPage: onJumpToPage,
      onRemoveBookmark: onRemoveBookmark,
      onRemoveAnnotation: onRemoveAnnotation,
      onExportNotes: onExportNotes,
      onSearch: onSearch,
    ),
  );

  @override
  State<BookReaderStudyDrawer> createState() => _BookReaderStudyDrawerState();
}

class _BookReaderStudyDrawerState extends State<BookReaderStudyDrawer> {
  final _searchCtrl = TextEditingController();
  bool _searching = false;
  List<BookSearchHit> _hits = const [];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty || _searching) return;
    setState(() => _searching = true);
    try {
      final res = await widget.onSearch(q);
      if (mounted) setState(() => _hits = res);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final h = MediaQuery.sizeOf(context).height * 0.78;
    return SafeArea(
      child: Container(
        height: h,
        margin: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.barSurface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.inkMuted.withValues(alpha: 0.22)),
        ),
        child: DefaultTabController(
          length: 4,
          child: Column(
            children: [
              TabBar(
                labelColor: p.accent,
                unselectedLabelColor: p.inkMuted,
                indicatorColor: p.accent,
                isScrollable: true,
                tabs: [
                  Tab(text: 'Índice (${widget.outline.length})'),
                  Tab(text: 'Marcadores (${widget.record.bookmarks.length})'),
                  Tab(text: 'Notas (${widget.record.annotations.length})'),
                  const Tab(text: 'Buscar'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildOutline(p),
                    _buildBookmarks(p),
                    _buildAnnotations(p),
                    _buildSearch(p),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
