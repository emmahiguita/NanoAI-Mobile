// browser_devtools_pc7_view.dart — Panel del Plugin PC7 (Context7 Docs MCP) en DevTools.
// QUÉ HACE: Conecta las tecnologías reales detectadas en la página abierta (React, Next.js, Vue,
//   Tailwind, Firebase, etc.) o cualquier librería con el servidor MCP de Context7.
// CÓMO FUNCIONA: Respeta `pc7_context7` en [NanoPluginManager], invoca [BrowserPc7Service] por
//   Streamable HTTP JSON-RPC (`resolve-library-id` + `query-docs`) y renderiza ejemplos reales.
// POR QUÉ EXISTE: Integra el Plugin PC7 directamente en el Inspector sin simulaciones (< 199 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/browser_pc7_service.dart';
import '../../application/nano_plugin_manager.dart';
import 'browser_dialog_helper.dart';
import 'nano_plugin_center_sheet.dart';

/// Vista interactiva del Plugin PC7 adaptada a vertical y horizontal con chips M3 Expressive.
class BrowserDevToolsPc7View extends ConsumerStatefulWidget {
  const BrowserDevToolsPc7View({super.key, required this.detectedLibraries});
  final List<String> detectedLibraries;

  @override
  ConsumerState<BrowserDevToolsPc7View> createState() => _BrowserDevToolsPc7ViewState();
}

class _BrowserDevToolsPc7ViewState extends ConsumerState<BrowserDevToolsPc7View> {
  final TextEditingController _libCtrl = TextEditingController();
  final TextEditingController _queryCtrl = TextEditingController(
    text: 'API patterns, network handling and best practices',
  );
  bool _loading = false;
  Pc7QueryOutcome? _outcome;

  @override
  void initState() {
    super.initState();
    if (widget.detectedLibraries.isNotEmpty) _libCtrl.text = widget.detectedLibraries.first;
  }

  @override
  void dispose() {
    _libCtrl.dispose();
    _queryCtrl.dispose();
    super.dispose();
  }

  /// Ejecuta la consulta MCP real contra Context7 y actualiza coincidencias + documentación.
  Future<void> _runQuery([String? overrideLibraryId]) async {
    final target = (overrideLibraryId ?? _libCtrl.text).trim();
    if (target.isEmpty || _loading) return;
    setState(() => _loading = true);
    final res = await ref.read(browserPc7ServiceProvider).searchAndQueryDocs(
          libraryOrId: target, query: _queryCtrl.text.trim(),
        );
    if (!mounted) return;
    setState(() {
      _outcome = res;
      _loading = false;
    });
  }

  /// Construye barra de tecnologías detectadas, buscador PC7 y visor monoespaciado.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = ref.watch(nanoPluginManagerProvider)['pc7_context7'] ?? true;
    if (!enabled) {
      return Center(
        child: Wrap(
          spacing: 8, runSpacing: 8, alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.extension_off_rounded, size: 20),
            const Text('Plugin PC7 desactivado', style: TextStyle(fontFamily: 'Inter', fontSize: 12)),
            FilledButton.tonal(
              onPressed: () => ref.read(nanoPluginManagerProvider.notifier).setEnabled('pc7_context7', true),
              child: const Text('Activar PC7'),
            ),
            OutlinedButton(onPressed: () => NanoPluginCenterSheet.show(context), child: const Text('Plugins')),
          ],
        ),
      );
    }
    final suggestions = <String>{...widget.detectedLibraries, 'flutter_inappwebview', 'React', 'Next.js', 'Tailwind CSS'};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Text(widget.detectedLibraries.isEmpty ? 'PC7:' : 'Detectado:',
                  style: TextStyle(fontFamily: 'Inter', fontSize: 11, color: scheme.onSurfaceVariant)),
              const SizedBox(width: 6),
              for (final lib in suggestions)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ActionChip(
                    visualDensity: VisualDensity.compact, shape: const StadiumBorder(),
                    label: Text(lib, style: const TextStyle(fontFamily: 'Inter', fontSize: 11)),
                    onPressed: () { _libCtrl.text = lib; _runQuery(lib); },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _libCtrl, style: const TextStyle(fontFamily: 'Inter', fontSize: 11.5),
                decoration: const InputDecoration(
                  hintText: 'Librería o /org/repo', isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onSubmitted: (_) => _runQuery(),
              ),
            ),
            const SizedBox(width: 6),
            FilledButton.tonal(
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: _loading ? null : () => _runQuery(),
              child: const Text('PC7', style: TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        TextField(
          controller: _queryCtrl, style: const TextStyle(fontFamily: 'Inter', fontSize: 11.5),
          decoration: const InputDecoration(
            hintText: 'Consulta técnica PC7...', isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
          onSubmitted: (_) => _runQuery(),
        ),
        if (_outcome != null && _outcome!.matches.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal, padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                for (final m in _outcome!.matches)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: ChoiceChip(
                      visualDensity: VisualDensity.compact, shape: const StadiumBorder(),
                      label: Text(m.libraryId, style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10)),
                      selected: _outcome!.selectedLibraryId == m.libraryId,
                      onSelected: (_) => _runQuery(m.libraryId),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Expanded(child: _buildOutcomePane(scheme)),
      ],
    );
  }

  /// Renderiza estado de carga, mensaje inicial o documentación oficial copiable.
  Widget _buildOutcomePane(ColorScheme scheme) {
    if (_loading) return const Center(child: CircularProgressIndicator.adaptive());
    if (_outcome == null) {
      return Center(
        child: Text(
          'Plugin PC7 activo (Context7 MCP en vivo) · Selecciona una librería o consulta.',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'Inter', fontSize: 11.5, color: scheme.onSurfaceVariant),
        ),
      );
    }
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _outcome!.content));
                BrowserDialogHelper.showFeedback(context, 'Documentación PC7 copiada');
              },
              icon: const Icon(Icons.copy_rounded, size: 14),
              label: const Text('Copiar', style: TextStyle(fontFamily: 'Inter', fontSize: 11)),
            ),
          ),
          SelectableText(
            _outcome!.content,
            style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, height: 1.36),
          ),
        ],
      ),
    );
  }
}
