part of 'library_book_reader_screen.dart';

extension _LibraryBookReaderViewport on _LibraryBookReaderScreenState {
  Widget _buildViewport(BookReaderPalette p) {
    final s = _settings;
    final body = (widget.document.isPdf && !s.pdfReflowMode)
        ? _buildPdfPage(p)
        : _buildTextPage(p, s);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: (d) {
        final w = MediaQuery.sizeOf(context).width;
        if (d.localPosition.dx <= w * 0.18) {
          final next = ((s.brightnessOverride ?? 1.0) - d.delta.dy / 320.0).clamp(0.35, 1.0);
          _updateSettings(s.copyWith(brightnessOverride: next));
        }
      },
      onHorizontalDragEnd: (d) {
        if (widget.document.isPdf &&
            !s.pdfReflowMode &&
            _zoomCtrl.value.getMaxScaleOnAxis() > 1.08) {
          return;
        }
        final v = d.primaryVelocity ?? 0;
        if (v < -380) _goToPage(_currentPage + 1);
        if (v > 380) _goToPage(_currentPage - 1);
      },
      onTapUp: (d) {
        final w = MediaQuery.sizeOf(context).width;
        if (d.localPosition.dx < w * 0.22) {
          _goToPage(_currentPage - 1);
        } else if (d.localPosition.dx > w * 0.78) {
          _goToPage(_currentPage + 1);
        } else {
          setState(() => _barsVisible = !_barsVisible);
        }
      },
      child: Opacity(
        opacity: (s.brightnessOverride ?? 1.0).clamp(0.35, 1.0),
        child: body,
      ),
    );
  }

  Widget _buildPdfPage(BookReaderPalette p) {
    final bytes = _currentPdfBytes;
    if (bytes == null) {
      return Center(
        child: _pageLoading
            ? CircularProgressIndicator(color: p.accent)
            : Text('No se pudo renderizar esta página.', style: TextStyle(color: p.inkMuted)),
      );
    }

    Widget image = Image.memory(
      bytes,
      gaplessPlayback: true,
      fit: BoxFit.contain,
    );
    if (p.invertPdf) {
      // Inversión suave de luminancia para leer PDFs oscuros sin deslumbrar de noche.
      image = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          -0.88, 0, 0, 0, 230,
          0, -0.88, 0, 0, 230,
          0, 0, -0.88, 0, 230,
          0, 0, 0, 1, 0,
        ]),
        child: image,
      );
    }

    return Center(
      child: InteractiveViewer(
        transformationController: _zoomCtrl,
        minScale: 0.9,
        maxScale: 5.0,
        onInteractionStart: (_) {},
        child: GestureDetector(
          onDoubleTap: () {
            _zoomCtrl.value = _zoomCtrl.value != Matrix4.identity()
                ? Matrix4.identity()
                : Matrix4.diagonal3Values(2.2, 2.2, 1.0);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: image,
          ),
        ),
      ),
    );
  }

  Widget _buildTextPage(BookReaderPalette p, BookReadingSettings s) {
    if (_pageLoading) {
      return Center(child: CircularProgressIndicator(color: p.accent));
    }
    final paragraphs = _splitParagraphs(_currentPageText);
    if (paragraphs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            widget.document.isPdf
                ? 'Esta página no contiene capa de texto (prueba el modo gráfico en Aa o activa OCR al analizar).'
                : '(Página sin contenido textual)',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.inkMuted, fontSize: 14),
          ),
        ),
      );
    }

    final family = BookReaderPalette.fontFamilyName(s.fontFamily);
    final isWide = MediaQuery.sizeOf(context).width >= 820;
    final horizontalPad = isWide
        ? ((MediaQuery.sizeOf(context).width - 680) / 2).clamp(s.horizontalPadding, 220.0)
        : s.horizontalPadding;

    return ListenableBuilder(
      listenable: _tts,
      builder: (context, _) {
        final activeIdx = _tts.isSpeaking ? _tts.activeParagraph : -1;
        return ListView.builder(
          controller: _scrollCtrl,
          padding: EdgeInsets.fromLTRB(horizontalPad, 72, horizontalPad, 96),
          itemCount: paragraphs.length,
          itemBuilder: (context, i) {
            final para = paragraphs[i];
            final isActiveTts = i == activeIdx;
            final kind = BookReaderMarkdownFormatter.classify(para);
            if (kind == BookParagraphKind.divider) {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: s.fontSize * 0.65),
                child: Divider(height: 1, color: p.inkMuted.withValues(alpha: 0.28)),
              );
            }
            final baseStyle = BookReaderMarkdownFormatter.resolveStyle(
              kind: kind,
              fontFamily: family,
              baseSize: s.fontSize,
              lineHeight: s.lineHeight,
              ink: p.ink,
              inkMuted: p.inkMuted,
              isFirstShort: para.length < 72 && i == 0,
            );
            final richSpan = BookReaderMarkdownFormatter.toTextSpan(
              para,
              baseStyle: baseStyle,
              codeBg: p.inkMuted.withValues(alpha: 0.12),
            );
            final isQuote = kind == BookParagraphKind.quote;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: EdgeInsets.only(bottom: s.fontSize * 0.72),
              padding: isActiveTts
                  ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
                  : (isQuote ? const EdgeInsets.only(left: 12, top: 2, bottom: 2) : EdgeInsets.zero),
              decoration: isActiveTts
                  ? BoxDecoration(color: p.highlightFill, borderRadius: BorderRadius.circular(10))
                  : (isQuote ? BoxDecoration(border: Border(left: BorderSide(color: p.accent, width: 2.5))) : null),
              child: SelectableText.rich(
                richSpan,
                contextMenuBuilder: (ctx, editableState) {
                  final val = editableState.textEditingValue;
                  final selected = val.selection.textInside(val.text).trim();
                  return AdaptiveTextSelectionToolbar.buttonItems(
                    anchors: editableState.contextMenuAnchors,
                    buttonItems: [
                      ...editableState.contextMenuButtonItems,
                      if (selected.isNotEmpty)
                        ContextMenuButtonItem(
                          label: 'Guardar cita / Nota',
                          onPressed: () {
                            editableState.hideToolbar();
                            _promptSaveAnnotation(selected);
                          },
                        ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}
