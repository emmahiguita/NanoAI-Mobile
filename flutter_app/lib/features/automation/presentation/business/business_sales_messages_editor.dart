import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/business_response_templates.dart';
import '../automation_visual_theme.dart';
import 'business_sales_message_fields.dart';
import 'nano_business_sections.dart';

/// Editor móvil de frases reales que consume BusinessConversationResolver.
/// Presenta casillas de texto de alto contraste con etiquetas claras y sin tarjetas pesadas.
class BusinessSalesMessagesEditor extends ConsumerStatefulWidget {
  const BusinessSalesMessagesEditor({super.key});

  @override
  ConsumerState<BusinessSalesMessagesEditor> createState() =>
      _BusinessSalesMessagesEditorState();
}

class _BusinessSalesMessagesEditorState
    extends ConsumerState<BusinessSalesMessagesEditor> {
  static const _fields = businessSalesMessageFields;
  bool _loading = true, _saving = false, _loadFailed = false;

  final Map<String, TextEditingController> _controllers = {};

  /// Carga override guardado o el texto actual que ya usa el agente como inicio editable.
  @override
  void initState() {
    super.initState();
    for (final field in _fields) {
      _controllers[field.key] = TextEditingController();
    }
    _hydrate();
  }

  /// Espera SQLite antes de permitir editar: el estado inicial del provider
  /// todavía puede estar vacío aunque existan frases guardadas del propietario.
  Future<void> _hydrate() async {
    try {
      await ref.read(businessFactsNotifierProvider.notifier).requireReady();
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
      return;
    }
    if (!mounted) return;
    final saved = ref
        .read(businessFactsNotifierProvider)
        .responseTemplates
        .phrases;
    for (final field in _fields) {
      _controllers[field.key]!.text =
          saved[field.key] ??
          BusinessResponseTemplates.editorDefaults[field.key] ??
          '';
    }
    setState(() {
      _loading = false;
      _loadFailed = false;
    });
  }

  /// Libera los controladores cuando se abandona el editor.
  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Valida variables conocidas y guarda en la sección SQLite del negocio.
  Future<void> _save() async {
    if (_loading || _saving || _loadFailed) return;
    final phrases = {
      for (final field in _fields)
        field.key: _controllers[field.key]!.text.trim(),
    };
    for (final entry in phrases.entries) {
      if (entry.value.isEmpty) return _notice('Cada frase debe tener texto.');
      final invalid = const BusinessResponseTemplates().invalidVariables(
        entry.key,
        entry.value,
      );
      if (invalid.isNotEmpty) {
        return _notice('Variable no disponible: {${invalid.first}}');
      }
    }
    setState(() => _saving = true);
    final saved = await ref
        .read(businessFactsNotifierProvider.notifier)
        .setResponseTemplates(
          BusinessResponseTemplates(phrases: Map.unmodifiable(phrases)),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) {
      Navigator.of(context).pop();
    } else {
      _notice('No se pudieron guardar los cambios.');
    }
  }

  /// Restaura los textos base recomendados en los campos editables.
  void _restoreDefaults() {
    for (final field in _fields) {
      _controllers[field.key]!.text =
          BusinessResponseTemplates.editorDefaults[field.key] ?? '';
    }
    _notice('Textos base restaurados. Pulsa Guardar para aplicar.');
  }

  /// Presenta errores de validación y persistencia sin ocultarlos.
  void _notice(String message) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(message)));

  /// Organiza las frases como campos multilinea legibles con tema visual coherente.
  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AutomationVisual.theme(context),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text('Mensajes de ventas'),
          actions: [
            IconButton(
              tooltip: 'Restaurar textos base',
              onPressed: _loading || _saving || _loadFailed
                  ? null
                  : _restoreDefaults,
              icon: const Icon(Icons.restart_alt_rounded, size: 20),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                onPressed: _loading || _saving || _loadFailed ? null : _save,
                icon: const Icon(Icons.save_outlined, size: 17),
                label: Text(_saving ? 'Guardando…' : 'Guardar'),
              ),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadFailed
            ? Center(
                child: TextButton(
                  onPressed: () async {
                    setState(() => _loading = true);
                    await ref
                        .read(businessFactsNotifierProvider.notifier)
                        .reload();
                    if (mounted) await _hydrate();
                  },
                  child: const Text(
                    'No se pudieron cargar los mensajes. Reintentar',
                  ),
                ),
              )
            : NanoBusinessList(
                children: [
                  for (final field in _fields)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 12, 2),
                      child: TextField(
                        controller: _controllers[field.key],
                        minLines: 2,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: field.title,
                          helperText: 'Variables: ${field.help}',
                          helperMaxLines: 4,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
