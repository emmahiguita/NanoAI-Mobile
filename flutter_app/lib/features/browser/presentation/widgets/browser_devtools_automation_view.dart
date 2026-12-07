// browser_devtools_automation_view.dart — Panel visual de Automatización Web + Shadow DOM (< 195 líneas).
// QUÉ HACE: Indexa elementos interactivos (`@1`, `@2`...) en DOM + Shadow DOM, ejecuta Clic,
//   Hover, Fill seguro (React/Vue/Select) y Extracción Estructurada JSON en vivo sin mocks.
// CÓMO FUNCIONA: Reutiliza [BrowserDomAutomationScripts] y [BrowserDomActionScripts] directamente
//   sobre [InAppWebViewController], y usa [BrowserDialogHelper.showFeedback] para avisos UI.
// POR QUÉ EXISTE: Pone automatización web real 100% interactiva dentro de Nano DevTools.
library;

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../domain/browser_dom_action_scripts.dart';
import '../../domain/browser_dom_automation_scripts.dart';
import '../../domain/browser_service_inspector_script.dart';
import 'browser_devtools_automation_list.dart';
import 'browser_dialog_helper.dart';

class BrowserDevToolsAutomationView extends StatefulWidget {
  const BrowserDevToolsAutomationView({
    super.key,
    required this.controller,
    required this.pageUrl,
  });

  final InAppWebViewController controller;
  final String pageUrl;

  @override
  State<BrowserDevToolsAutomationView> createState() =>
      _BrowserDevToolsAutomationViewState();
}

class _BrowserDevToolsAutomationViewState
    extends State<BrowserDevToolsAutomationView> {
  final _selectorCtrl = TextEditingController();
  final _valueCtrl = TextEditingController();
  bool _busy = false;
  List<Map<String, dynamic>> _nodes = const [];
  String _output = 'Pulsa "Indexar @id" para detectar inputs/botones (DOM + Shadow DOM).';

  @override
  void dispose() {
    _selectorCtrl.dispose();
    _valueCtrl.dispose();
    super.dispose();
  }

  Future<void> _runJs(String script, {bool parseIndex = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final raw = await widget.controller.evaluateJavascript(source: script);
      if (!mounted) return;
      final txt = '${raw ?? ''}';
      if (parseIndex) {
        final decoded = jsonDecode(txt) as Map<String, dynamic>;
        final merged = <Map<String, dynamic>>[
          for (final i in (decoded['inputs'] as List? ?? const []))
            if (i is Map) {...i.cast<String, dynamic>(), '_kind': 'input'},
          for (final a in (decoded['actions'] as List? ?? const []))
            if (a is Map) {...a.cast<String, dynamic>(), '_kind': 'action'},
        ];
        setState(() {
          _nodes = merged;
          _output = 'Indexados ${merged.length} nodos interactivos en ${decoded['url'] ?? widget.pageUrl}.';
        });
      } else {
        final pretty = _prettyJson(txt);
        setState(() => _output = pretty);
      }
    } catch (e) {
      if (mounted) BrowserDialogHelper.showFeedback(context, 'Error automatización: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _prettyJson(String raw) {
    try {
      final obj = jsonDecode(raw);
      return const JsonEncoder.withIndent('  ').convert(obj);
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            FilledButton.tonalIcon(
              onPressed: _busy ? null : () => _runJs(BrowserDomAutomationScripts.inspectInteractiveDeepScript, parseIndex: true),
              icon: const Icon(Icons.account_tree_outlined, size: 16),
              label: const Text('Indexar @id'),
            ),
            FilledButton.tonalIcon(
              onPressed: _busy ? null : () => _runJs(BrowserDomAutomationScripts.extractStructuredScript),
              icon: const Icon(Icons.table_chart_outlined, size: 16),
              label: const Text('Extraer JSON'),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _runJs(BrowserDomAutomationScripts.buildPressKeyScript(key: 'Enter', selector: _selectorCtrl.text.trim())),
              icon: const Icon(Icons.keyboard_return_rounded, size: 16),
              label: const Text('Enter'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextField(
                controller: _selectorCtrl,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: const InputDecoration(isDense: true, hintText: '@1 o selector CSS', border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 3,
              child: TextField(
                controller: _valueCtrl,
                style: const TextStyle(fontSize: 12),
                decoration: const InputDecoration(isDense: true, hintText: 'Texto para rellenar', border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Clic',
              onPressed: _busy || _selectorCtrl.text.trim().isEmpty
                  ? null
                  : () => _runJs(BrowserDomActionScripts.buildClickScript(selector: _selectorCtrl.text.trim())),
              icon: const Icon(Icons.touch_app_outlined, size: 18),
            ),
            IconButton(
              tooltip: 'Rellenar',
              onPressed: _busy || _selectorCtrl.text.trim().isEmpty
                  ? null
                  : () => _runJs(BrowserDomActionScripts.buildFillFormScript(selector: _selectorCtrl.text.trim(), value: _valueCtrl.text)),
              icon: const Icon(Icons.edit_note_rounded, size: 19),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_nodes.isNotEmpty)
          BrowserDevToolsAutomationList(
            nodes: _nodes,
            onSelect: (idTag) => setState(() => _selectorCtrl.text = idTag),
            onHighlight: (idTag, rawSel) {
              setState(() => _selectorCtrl.text = idTag);
              BrowserServiceInspector.inspectSelector(widget.controller, rawSel);
            },
            onHover: (idTag) => _runJs(BrowserDomAutomationScripts.buildHoverScript(selector: idTag)),
            onClick: (idTag) => _runJs(BrowserDomActionScripts.buildClickScript(selector: idTag)),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Stack(
              children: [
                SingleChildScrollView(child: SelectableText(_output, style: const TextStyle(fontFamily: 'monospace', fontSize: 11))),
                Positioned(
                  right: 0,
                  top: 0,
                  child: IconButton(
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _output));
                      BrowserDialogHelper.showFeedback(context, 'Resultado copiado');
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
