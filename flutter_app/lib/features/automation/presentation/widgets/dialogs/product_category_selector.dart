import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../automation_visual_theme.dart';

part 'product_category_dialog.part.dart';

/// Selector integrado estilo iOS con hoja inferior de categorías y alta local.
class ProductCategorySelector extends StatefulWidget {
  const ProductCategorySelector({
    super.key,
    required this.controller,
    this.enabled = true,
  });
  final TextEditingController controller;
  final bool enabled;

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
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loadFailed) setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _custom = prefs.getStringList(_key) ?? [];
        _busy = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _edit([String? previous]) async {
    if (_busy || _loadFailed || !widget.enabled) return;
    final name = await showProductCategoryDialog(context, previous: previous);
    if (!mounted || !widget.enabled || name == null || name == previous) return;
    if (name.isEmpty ||
        _defaults.any((d) => d.toLowerCase() == name.toLowerCase())) {
      _message('Escribe un nombre distinto a las categorías base.');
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

  Future<void> _openPicker() async {
    if (!widget.enabled) return;
    HapticFeedback.selectionClick();
    final current = widget.controller.text.trim();
    final options = [
      ..._defaults,
      ..._custom,
      if (current.isNotEmpty &&
          !_defaults.contains(current) &&
          !_custom.contains(current))
        current,
    ];
    final picked = await showProductCategoryPickerSheet(
      context,
      current: current,
      options: options,
    );
    if (!mounted || picked == null) return;
    setState(() => widget.controller.text = picked);
  }

  void _message(String text) {
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final current = widget.controller.text.trim();
    final hasValue = current.isNotEmpty;

    return InkWell(
      onTap: widget.enabled ? _openPicker : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Categoría',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: visual.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hasValue ? current : 'Seleccionar categoría',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: hasValue
                              ? visual.text
                              : visual.textMuted.withValues(alpha: 0.58),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: visual.textMuted,
                ),
              ],
            ),
            if (_loadFailed)
              TextButton.icon(
                onPressed: widget.enabled && !_busy ? _load : null,
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text(
                  'Reintentar categorías',
                  style: TextStyle(fontSize: 12),
                ),
              )
            else
              buildCategoryManageMenu(
                visual: visual,
                enabled: widget.enabled && !_busy,
                custom: _custom,
                onSelect: _edit,
              ),
          ],
        ),
      ),
    );
  }
}
