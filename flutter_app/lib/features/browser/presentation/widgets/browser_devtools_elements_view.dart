// browser_devtools_elements_view.dart — Inspector de Elementos DOM en vivo.
// QUÉ HACE: Presenta el árbol DOM jerárquico vivo, el Selector Visual táctil y enlaza
//   [BrowserDevToolsElementStylesPane] para editar estilos CSS y leer el Box Model.
// CÓMO FUNCIONA: Al tocar un nodo o usar el selector visual, invoca [BrowserServiceInspector]
//   para resaltar el elemento real en el WebView sin recargar la sesión.
// POR QUÉ EXISTE: Ofrece inspección DOM estilo escritorio (< 199 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../domain/browser_service_inspector_script.dart';
import 'browser_devtools_element_styles_pane.dart';
import 'browser_dialog_helper.dart';

class BrowserDevToolsElementsView extends StatefulWidget {
  const BrowserDevToolsElementsView({
    super.key,
    required this.controller,
    required this.snapshot,
    required this.selectedElement,
    required this.isPickerActive,
    required this.onTogglePicker,
    required this.onElementSelected,
  });

  final InAppWebViewController controller;
  final BrowserServiceSnapshot? snapshot;
  final BrowserInspectedElement? selectedElement;
  final bool isPickerActive;
  final VoidCallback onTogglePicker;
  final ValueChanged<BrowserInspectedElement?> onElementSelected;

  @override
  State<BrowserDevToolsElementsView> createState() =>
      _BrowserDevToolsElementsViewState();
}

class _BrowserDevToolsElementsViewState
    extends State<BrowserDevToolsElementsView> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _cssEditCtrl = TextEditingController();
  String _query = '';
  bool _rawHtmlMode = false;

  @override
  void didUpdateWidget(covariant BrowserDevToolsElementsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sincroniza el editor CSS cuando el usuario elige otro nodo con el selector visual táctil.
    if (oldWidget.selectedElement?.selector != widget.selectedElement?.selector) {
      _cssEditCtrl.text = widget.selectedElement?.attributes['style'] ?? '';
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _cssEditCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectNode(String selector) async {
    final el = await BrowserServiceInspector.inspectSelector(widget.controller, selector);
    if (!mounted) return;
    _cssEditCtrl.text = el?.attributes['style'] ?? '';
    widget.onElementSelected(el);
  }

  Future<void> _applyLiveCss(String selector) async {
    final el = await BrowserServiceInspector.applyElementMutation(
      widget.controller,
      selector: selector,
      inlineStyle: _cssEditCtrl.text.trim(),
    );
    if (mounted && el != null) widget.onElementSelected(el);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final snap = widget.snapshot;
    final sel = widget.selectedElement;
    final q = _query.toLowerCase();
    final nodes = (snap?.domNodes ?? const <BrowserDomNodeSummary>[]).where((n) {
      if (q.isEmpty) return true;
      return n.compactLabel.toLowerCase().contains(q) ||
          n.textPreview.toLowerCase().contains(q) ||
          n.attrsSummary.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 10),
                backgroundColor: widget.isPickerActive ? scheme.primary : null,
                foregroundColor: widget.isPickerActive ? scheme.onPrimary : null,
              ),
              onPressed: widget.onTogglePicker,
              icon: const Icon(Icons.ads_click_rounded, size: 15),
              label: Text(widget.isPickerActive ? 'Toca...' : 'Elegir', style: const TextStyle(fontSize: 11)),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: _searchCtrl, style: const TextStyle(fontSize: 11.5),
                decoration: InputDecoration(
                  hintText: 'Filtrar DOM (${snap?.domElementsCount ?? 0})', isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  prefixIcon: const Icon(Icons.search_rounded, size: 16),
                  prefixIconConstraints: const BoxConstraints(minWidth: 30, minHeight: 28),
                ),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: _rawHtmlMode ? 'Árbol DOM' : 'HTML fuente',
              onPressed: () => setState(() => _rawHtmlMode = !_rawHtmlMode),
              icon: Icon(_rawHtmlMode ? Icons.account_tree_outlined : Icons.code_rounded, size: 18),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Copiar HTML',
              onPressed: (snap?.htmlSource.isEmpty ?? true)
                  ? null
                  : () {
                      Clipboard.setData(ClipboardData(text: snap!.htmlSource));
                      BrowserDialogHelper.showFeedback(context, 'HTML copiado');
                    },
              icon: const Icon(Icons.copy_rounded, size: 17),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: _rawHtmlMode
              ? SingleChildScrollView(
                  child: SelectableText(
                    snap?.htmlSource ?? '',
                    style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11),
                  ),
                )
              : ListView.builder(
                  itemCount: nodes.length,
                  itemBuilder: (_, i) {
                    final n = nodes[i];
                    final active = sel?.selector == n.selector;
                    return InkWell(
                      onTap: () => _selectNode(n.selector),
                      child: Container(
                        color: active ? scheme.primaryContainer.withValues(alpha: 0.38) : null,
                        padding: EdgeInsets.fromLTRB(6.0 + (n.depth * 10.0), 4, 6, 4),
                        child: Text.rich(
                          TextSpan(
                            style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11),
                            children: [
                              TextSpan(
                                text: n.compactLabel,
                                style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
                              ),
                              if (n.attrsSummary.isNotEmpty)
                                TextSpan(
                                  text: ' ${n.attrsSummary}',
                                  style: TextStyle(color: scheme.onSurfaceVariant),
                                ),
                              if (n.textPreview.isNotEmpty)
                                TextSpan(
                                  text: ' "${n.textPreview}"',
                                  style: TextStyle(color: scheme.onSurface),
                                ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (sel != null)
          BrowserDevToolsElementStylesPane(
            element: sel,
            cssController: _cssEditCtrl,
            maxHeight: MediaQuery.sizeOf(context).height * 0.28,
            onApplyCss: () => _applyLiveCss(sel.selector),
            onClose: () => widget.onElementSelected(null),
          ),
      ],
    );
  }
}
