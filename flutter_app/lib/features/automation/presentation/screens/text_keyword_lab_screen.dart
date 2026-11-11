import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/agent_dependencies.dart';
import '../../engine/execution/text_keyword_case.dart';
import '../../engine/execution/verified_text_keyword.dart';
import '../../engine/perception/nano_selector.dart';

/// Superficie de diagnóstico sin efectos externos, compartida con el ejecutor PC.
class TextKeywordLabScreen extends ConsumerStatefulWidget {
  const TextKeywordLabScreen({super.key});

  @override
  ConsumerState<TextKeywordLabScreen> createState() =>
      _TextKeywordLabScreenState();
}

class _TextKeywordLabScreenState extends ConsumerState<TextKeywordLabScreen> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final _case = _load();
  var _status = 'Listo';
  var _busy = false;
  String get _package => appFlavor == 'personalValidation'
      ? 'dev.nanoai.mobile.validation'
      : 'dev.nanoai.mobile';

  /// Carga el mismo archivo que consume el ejecutor del PC.
  Future<TextKeywordCase> _load() async {
    final value = TextKeywordCase.decode(
      await rootBundle.loadString('assets/config/nano_text_keyword_case.json'),
    );
    if (mounted) _replace(value.initialText);
    return value;
  }

  /// Aplica la acción semántica al campo de diagnóstico y sitúa el cursor.
  void _replace(String value) {
    _text.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  /// Restablece las condiciones de entrada fuera del intervalo medido.
  void _reset(TextKeywordCase scenario) {
    _focus.unfocus();
    _replace(scenario.initialText);
  }

  /// Alterna las rutas sobre el mismo campo y detiene la serie ante un fallo.
  Future<void> _run(TextKeywordCase scenario, {required bool compare}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = 'Ejecutando…';
    });
    final keyword = VerifiedTextKeyword(ref.read(agentExecutorProvider));
    final selector = NanoSelector(
      packageName: _package,
      editable: true,
      resourceId: scenario.resourceId(_package, scenario.field),
    );
    final separate = <TextKeywordResult>[];
    final shared = <TextKeywordResult>[];
    var status = 'Cancelado';
    try {
      for (var i = 0; i < (compare ? 40 : 1); i++) {
        _reset(scenario);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        final reuse = !compare || i.isOdd;
        final result = await keyword.run(
          selector,
          scenario.text,
          timeout: scenario.timeout,
          expectedBefore: scenario.initialText,
          reuseSnapshot: reuse,
        );
        (reuse ? shared : separate).add(result);
        status = compare
            ? '${_summary('Separada', separate)}\n${_summary('Compartida', shared)}'
            : '${result.verified ? 'Texto verificado' : result.status} · '
                  '${(result.elapsedUs / 1000).toStringAsFixed(1)} ms';
        if (!result.verified) {
          if (compare) status += '\nDetenido: ${result.status}';
          break;
        }
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      }
    } catch (_) {
      status = 'Error de ejecución';
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = status;
        });
      }
    }
  }

  /// Resume latencia solo para escrituras confirmadas e informa los fallos.
  String _summary(String name, List<TextKeywordResult> runs) {
    final times = runs.where((r) => r.verified).map((r) => r.elapsedUs).toList()
      ..sort();
    final failed = runs.length - times.length;
    if (times.isEmpty) return '$name · 0 confirmadas · $failed fallos';
    final mid = times.length ~/ 2;
    final median = times.length.isOdd
        ? times[mid]
        : (times[mid - 1] + times[mid]) / 2;
    final p95 = times[(times.length * .95).ceil() - 1];
    return '$name · ${times.length} confirmadas · $failed fallos · '
        'mediana ${(median / 1000).toStringAsFixed(1)} ms · p95 ${(p95 / 1000).toStringAsFixed(1)} ms';
  }

  /// Libera el editor y su foco al salir de la pantalla.
  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Expone identificadores estables a Nano y UI Automator.
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Escritura verificada')),
    body: FutureBuilder<TextKeywordCase>(
      future: _case,
      builder: (context, snapshot) {
        final scenario = snapshot.data;
        if (scenario == null) {
          return Center(
            child: snapshot.hasError
                ? const Text('Caso de escritura no disponible')
                : const CircularProgressIndicator(),
          );
        }
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ListenableBuilder(
                listenable: Listenable.merge([_text, _focus]),
                builder: (context, _) {
                  return Semantics(
                    identifier: scenario.resourceId(_package, scenario.field),
                    label: 'Campo de diagnóstico',
                    value: _text.text,
                    textField: true,
                    focusable: true,
                    focused: _focus.hasFocus,
                    enabled: true,
                    onTap: _focus.requestFocus,
                    onSetText: _replace,
                    child: ExcludeSemantics(
                      child: TextField(
                        controller: _text,
                        focusNode: _focus,
                        decoration: const InputDecoration(
                          labelText: 'Campo de diagnóstico',
                        ),
                      ),
                    ),
                  );
                },
              ),
              Semantics(
                identifier: scenario.resourceId(_package, scenario.reset),
                child: TextButton(
                  onPressed: _busy ? null : () => _reset(scenario),
                  child: const Text('Restaurar campo'),
                ),
              ),
              FilledButton(
                onPressed: _busy ? null : () => _run(scenario, compare: false),
                child: const Text('Ejecutar en Nano'),
              ),
              TextButton(
                onPressed: _busy ? null : () => _run(scenario, compare: true),
                child: const Text('Comparar latencia en Nano'),
              ),
              Semantics(liveRegion: true, child: Text(_status)),
            ],
          ),
        );
      },
    ),
  );
}
