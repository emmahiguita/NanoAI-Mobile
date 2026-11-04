import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Gestiona las opciones locales y escribe la seleccion en el borrador del producto.
class ProductCategorySelector extends StatefulWidget {
  const ProductCategorySelector({super.key, required this.controller});
  final TextEditingController controller;

  @override
  State<ProductCategorySelector> createState() =>
      _ProductCategorySelectorState();
}

class _ProductCategorySelectorState extends State<ProductCategorySelector> {
  static const _key = 'nano_store_custom_categories';
  static const _defaults = [
    'Productos',
    'Proyectos',
    'Aplicaciones',
    'Repositorios',
    'Moda',
    'Servicios',
    'Tecnología',
    'Hogar',
    'Alimentos',
    'Otros',
  ];
  List<String> _custom = [];
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Recupera las categorias guardadas antes de habilitar cambios.
  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _custom = prefs.getStringList(_key) ?? [];
        _busy = false;
      });
    } catch (_) {
      if (mounted) _message('No se pudieron cargar las categorías guardadas.');
    }
  }

  /// Edita el nombre localmente y selecciona el resultado solo al guardarlo.
  Future<void> _edit([String? previous]) async {
    if (_busy) return;
    var draft = previous ?? '';
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(
          previous == null ? 'Nueva categoría' : 'Renombrar categoría',
        ),
        content: TextFormField(
          initialValue: previous,
          autofocus: true,
          maxLength: 48,
          decoration: const InputDecoration(
            labelText: 'Nombre',
            hintText: 'Ej. Accesorios',
          ),
          onChanged: (value) => draft = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, draft.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (!mounted || name == null || name == previous) return;
    if (name.isEmpty ||
        [..._defaults, ..._custom].any(
          (value) =>
              value != previous && value.toLowerCase() == name.toLowerCase(),
        )) {
      _message('Escribe un nombre nuevo y distinto.');
      return;
    }
    setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final next = [..._custom.where((value) => value != previous), name];
      if (!await prefs.setStringList(_key, next)) {
        throw StateError('Categoría no guardada');
      }
      if (!mounted) return;
      setState(() {
        _custom = next;
        widget.controller.text = name;
      });
    } catch (_) {
      if (mounted) _message('No se pudo guardar la categoría.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Comunica errores de carga o guardado en el formulario.
  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Las categorias anteriores permanecen disponibles al editar sus fichas.
  @override
  Widget build(BuildContext context) {
    final current = widget.controller.text.trim();
    final options = {..._defaults, ..._custom, if (current.isNotEmpty) current};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey(current),
          initialValue: current.isEmpty ? null : current,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Categoría'),
          hint: const Text('Selecciona una categoría'),
          items: [
            for (final option in options)
              DropdownMenuItem(
                value: option,
                child: Text(option, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) =>
              setState(() => widget.controller.text = value ?? ''),
        ),
        PopupMenuButton<String>(
          enabled: !_busy,
          tooltip: 'Gestionar categorías',
          onSelected: (value) => _edit(value.isEmpty ? null : value),
          itemBuilder: (_) => [
            const PopupMenuItem(value: '', child: Text('Nueva categoría')),
            for (final value in _custom)
              PopupMenuItem(value: value, child: Text('Renombrar: $value')),
          ],
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Text('Gestionar categorías'),
          ),
        ),
      ],
    );
  }
}
