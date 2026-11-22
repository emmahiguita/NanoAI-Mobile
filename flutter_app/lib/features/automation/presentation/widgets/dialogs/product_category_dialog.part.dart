part of 'product_category_selector.dart';

/// Hoja inferior estilo iOS para seleccionar la categoría del producto.
Future<String?> showProductCategoryPickerSheet(
  BuildContext context, {
  required String current,
  required List<String> options,
}) {
  final visual = AutomationVisual.of(context);
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: visual.cardStart,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: visual.line,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Text(
                  'Seleccionar categoría',
                  style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: visual.text,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: visual.line.withValues(alpha: 0.4)),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                _categoryTile(ctx, visual, '', 'Sin categoría', current == ''),
                for (final option in options)
                  _categoryTile(
                    ctx,
                    visual,
                    option,
                    option,
                    current == option,
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _categoryTile(
  BuildContext context,
  AutomationVisualPalette visual,
  String value,
  String label,
  bool selected,
) => ListTile(
  dense: true,
  title: Text(
    label,
    style: TextStyle(
      fontSize: 14,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      color: selected ? visual.accent : visual.text,
    ),
  ),
  trailing: selected
      ? Icon(Icons.check_rounded, size: 18, color: visual.accent)
      : null,
  onTap: () {
    HapticFeedback.selectionClick();
    Navigator.pop(context, value);
  },
);

/// Botón discreto para crear o renombrar categorías personalizadas.
Widget buildCategoryManageMenu({
  required AutomationVisualPalette visual,
  required bool enabled,
  required List<String> custom,
  required ValueChanged<String?> onSelect,
}) => Align(
  alignment: Alignment.centerRight,
  child: PopupMenuButton<String>(
    enabled: enabled,
    tooltip: 'Gestionar categorías',
    onSelected: (value) => onSelect(value.isEmpty ? null : value),
    itemBuilder: (_) => [
      const PopupMenuItem(value: '', child: Text('Nueva categoría')),
      for (final value in custom)
        PopupMenuItem(value: value, child: Text('Renombrar: $value')),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.tune_rounded, size: 14, color: visual.accent),
          const SizedBox(width: 4),
          Text(
            'Gestionar categorías',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: visual.accent,
            ),
          ),
        ],
      ),
    ),
  ),
);

/// Diálogo compacto para crear o renombrar una categoría personalizada.
Future<String?> showProductCategoryDialog(
  BuildContext context, {
  String? previous,
}) {
  var draft = previous ?? '';
  return showDialog<String>(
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
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          labelText: 'Nombre',
          hintText: 'Ej. Accesorios',
        ),
        onChanged: (value) => draft = value,
        onFieldSubmitted: (value) => Navigator.pop(context, value.trim()),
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
}
