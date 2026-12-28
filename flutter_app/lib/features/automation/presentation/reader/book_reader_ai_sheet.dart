import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/runtime_engine.dart';
import '../../engine/reader/book_reader_ai_analyzer.dart';
import 'book_reader_theme_palette.dart';

part 'book_reader_ai_widgets.part.dart';

/// Estudio IA y RAG anti-spoiler sobre el capítulo actual o páginas leídas del libro.
///
/// **QUÉ HACE:**
/// Resume tramos del libro sin tope de 1.800 chars y responde consultas contextuales
/// usando solo páginas hasta [currentPage] (< 155 líneas).
class BookReaderAiSheet extends ConsumerStatefulWidget {
  const BookReaderAiSheet({
    super.key,
    required this.palette,
    required this.bookTitle,
    required this.currentPage,
    required this.totalPages,
    required this.loadRange,
    required this.onSaveNote,
  });

  final BookReaderPalette palette;
  final String bookTitle;
  final int currentPage;
  final int totalPages;
  final Future<Map<int, String>> Function(int startPage, int endPage) loadRange;
  final Future<void> Function(String quote, String note) onSaveNote;

  static Future<void> show(
    BuildContext context, {
    required BookReaderPalette palette,
    required String bookTitle,
    required int currentPage,
    required int totalPages,
    required Future<Map<int, String>> Function(int startPage, int endPage) loadRange,
    required Future<void> Function(String quote, String note) onSaveNote,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => BookReaderAiSheet(
      palette: palette,
      bookTitle: bookTitle,
      currentPage: currentPage,
      totalPages: totalPages,
      loadRange: loadRange,
      onSaveNote: onSaveNote,
    ),
  );

  @override
  ConsumerState<BookReaderAiSheet> createState() => _BookReaderAiSheetState();
}

class _BookReaderAiSheetState extends ConsumerState<BookReaderAiSheet> {
  static const _analyzer = BookReaderAiAnalyzer();
  final _questionCtrl = TextEditingController();
  bool _busy = false;
  BookAiAnalysisResult? _result;

  @override
  void initState() {
    super.initState();
    _analyzeWindow();
  }

  @override
  void dispose() {
    _questionCtrl.dispose();
    super.dispose();
  }

  Future<void> _analyzeWindow() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final engineStatus = ref.read(runtimeEngineProvider);
      final toPage = (widget.currentPage + 4).clamp(widget.currentPage, widget.totalPages);
      final res = await _analyzer.analyzeSection(
        bookTitle: widget.bookTitle,
        fromPage: widget.currentPage,
        toPage: toPage,
        loadRange: widget.loadRange,
        runtimeEngine: ref.read(runtimeEngineProvider.notifier),
        engineIsLive: engineStatus.isLive,
      );
      if (mounted) setState(() => _result = res);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _askQuestion() async {
    final q = _questionCtrl.text.trim();
    if (q.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final engineStatus = ref.read(runtimeEngineProvider);
      final res = await _analyzer.askUpToCurrentPage(
        bookTitle: widget.bookTitle,
        question: q,
        currentPage: widget.currentPage,
        loadRange: widget.loadRange,
        runtimeEngine: ref.read(runtimeEngineProvider.notifier),
        engineIsLive: engineStatus.isLive,
      );
      if (mounted) setState(() => _result = res);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final res = _result;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 10, 10, 10 + bottomInset),
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.barSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: p.inkMuted.withValues(alpha: 0.22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(CupertinoIcons.sparkles, color: p.accent, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      res == null
                          ? 'Analizando pág. ${widget.currentPage}...'
                          : '${res.providerLabel} · ${res.pagesCoveredLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.ink, fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.refresh_rounded, color: p.inkMuted, size: 19),
                    tooltip: 'Reanalizar sección actual',
                    onPressed: _busy ? null : _analyzeWindow,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: _busy
                    ? const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
                    : SingleChildScrollView(
                        child: SelectableText(
                          res?.body ?? '',
                          style: TextStyle(color: p.ink, fontSize: 13.5, height: 1.5),
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              _BookAiActionFooter(
                palette: p,
                currentPage: widget.currentPage,
                busy: _busy,
                controller: _questionCtrl,
                result: res,
                onAsk: _askQuestion,
                onSaveNote: widget.onSaveNote,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
