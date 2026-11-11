import 'package:flutter/material.dart';
import 'package:nanoai/core/services/api_provider_probe.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/core/widgets/markdown/adaptive_markdown_renderer.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';

/// Conversación temporal con el borrador actual. Cada envío es manual y usa
/// el mismo generador del chat principal.
class ApiProviderTestChat extends StatefulWidget {
  const ApiProviderTestChat({
    super.key,
    required this.store,
    required this.config,
    required this.apiKey,
    required this.onVerified,
  });

  final ApiProviderSettingsStore store;
  final ApiProviderConfig config;
  final String apiKey;
  final VoidCallback onVerified;

  @override
  State<ApiProviderTestChat> createState() => _ApiProviderTestChatState();
}

class _ApiProviderTestChatState extends State<ApiProviderTestChat> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <({bool user, String text})>[];
  final _history = <Map<String, String>>[];
  ApiProviderProbe? _probe;
  String? _error;

  /// Cierra el cliente temporal al salir. Los mensajes solo viven en esta ruta.
  @override
  void dispose() {
    _probe?.close();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Envía un turno a la vez y conserva solo pares respondidos como contexto.
  Future<void> _send() async {
    final prompt = _input.text.trim();
    if (_probe != null || prompt.isEmpty) return;
    final probe = _probe = ApiProviderProbe();
    _input.clear();
    setState(() {
      _error = null;
      _messages.add((user: true, text: prompt));
      if (_messages.length > 40) _messages.removeAt(0);
    });
    _revealLast();
    try {
      final reply = await probe.testResponse(
        store: widget.store,
        config: widget.config,
        key: widget.apiKey,
        prompt: prompt,
        history: _history,
      );
      if (!mounted) return;
      _history.addAll([
        {'role': 'user', 'content': prompt},
        {'role': 'assistant', 'content': reply},
      ]);
      if (_history.length > 8) _history.removeRange(0, 2);
      setState(() => _messages.add((user: false, text: reply)));
      widget.onVerified();
    } on ApiProviderException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Object {
      if (mounted) setState(() => _error = 'La prueba se interrumpió.');
    } finally {
      probe.close();
      if (mounted) {
        setState(() => _probe = null);
        _revealLast();
      }
    }
  }

  /// Muestra el resultado más reciente después de que la lista mida su altura.
  void _revealLast() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  /// Presenta mensajes reales y señala la espera o el error junto al turno.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final waiting = _probe != null;
    return Scaffold(
      appBar: AppBar(
        title: const NanoDrawerHeader(child: Text('Chat de prueba')),
      ),
      body: SafeArea(
        top: false,
        child: NanoViewportColumn(
          footer: _composer(waiting),
          body: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '${widget.config.provider.label} · ${widget.config.model}',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              const Text('Escribe un mensaje. El envío puede consumir cuota.'),
              const SizedBox(height: 16),
              for (final message in _messages)
                Align(
                  alignment: message.user
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 520),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: message.user
                          ? scheme.primaryContainer
                          : scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: message.user
                        ? SelectableText(
                            message.text,
                            style: TextStyle(color: scheme.onPrimaryContainer),
                          )
                        : AdaptiveMarkdownRenderer(
                            data: message.text,
                            selectable: true,
                          ),
                  ),
                ),
              if (waiting) ...[
                const LinearProgressIndicator(),
                Semantics(
                  liveRegion: true,
                  child: const Text('Esperando respuesta del proveedor…'),
                ),
              ],
              if (_error case final error?)
                Semantics(
                  liveRegion: true,
                  child: Text(error, style: TextStyle(color: scheme.error)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// El botón y la acción del teclado pasan por el mismo envío explícito.
  Widget _composer(bool waiting) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _input,
            maxLength: 2000,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _send(),
            decoration: const InputDecoration(
              labelText: 'Mensaje de prueba',
              counterText: '',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _input,
          builder: (_, value, _) => IconButton.filled(
            tooltip: 'Enviar mensaje de prueba',
            onPressed: waiting || value.text.trim().isEmpty ? null : _send,
            icon: const Icon(Icons.arrow_upward_rounded),
          ),
        ),
      ],
    ),
  );
}
