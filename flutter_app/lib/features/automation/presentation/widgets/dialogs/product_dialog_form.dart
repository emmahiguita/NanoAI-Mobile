import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../automation_visual_theme.dart';
import 'product_media_picker.dart';
import 'product_category_selector.dart';

class ProductDialogForm extends StatelessWidget {
  const ProductDialogForm({
    super.key,
    required this.name,
    required this.details,
    required this.price,
    required this.stock,
    required this.sku,
    required this.category,
    required this.variants,
    required this.isAvailable,
    required this.onAvailabilityChanged,
    this.imagePath,
    required this.onPickMedia,
    required this.onRemoveMedia,
    this.error,
  });

  final TextEditingController name,
      details,
      price,
      stock,
      sku,
      category,
      variants;
  final bool isAvailable;
  final ValueChanged<bool> onAvailabilityChanged;
  final String? imagePath;
  final VoidCallback onPickMedia, onRemoveMedia;
  final String? error;

  /// Prioriza nombre, categoria y precio. Los campos opcionales conservan
  /// sus controladores al plegarse y se guardan con el contrato existente.
  @override
  Widget build(BuildContext context) {
    final visual = AutomationVisual.of(context);
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(error!, style: TextStyle(color: colors.error)),
              ),
            ),
          _field(name, 'Nombre de la ficha *', 'Ej. Buen Tiempo'),
          const SizedBox(height: 12),
          ProductCategorySelector(controller: category),
          const SizedBox(height: 12),
          _field(price, 'Precio *', '0', numeric: true, prefix: r'$ '),
          const SizedBox(height: 8),
          _field(
            details,
            'Descripción',
            'Ej. Qué ofrece, para quién y qué incluye',
            maxLines: 3,
          ),
          const SizedBox(height: 8),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Detalles opcionales'),
            children: [
              _field(sku, 'Referencia', 'Ej. BT-01'),
              const SizedBox(height: 12),
              _field(stock, 'Stock', 'Ej. 10', numeric: true),
              const SizedBox(height: 12),
              _field(variants, 'Variantes', 'Ej. S, M, L'),
              const SizedBox(height: 12),
              ProductMediaPicker(
                imagePath: imagePath,
                onPickMedia: onPickMedia,
                onRemoveMedia: onRemoveMedia,
                visual: visual,
                isDark: visual.isDark,
              ),
            ],
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Disponible en el catálogo'),
            value: isAvailable,
            onChanged: onAvailabilityChanged,
          ),
        ],
      ),
    );
  }

  /// Usa el estilo del tema y mantiene la entrada numerica de precio e inventario.
  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    int maxLines = 1,
    bool numeric = false,
    String? prefix,
  }) => TextField(
    controller: controller,
    maxLines: maxLines,
    keyboardType: numeric
        ? TextInputType.number
        : (maxLines > 1 ? TextInputType.multiline : TextInputType.text),
    inputFormatters: numeric ? [FilteringTextInputFormatter.digitsOnly] : null,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefix,
    ),
  );
}
