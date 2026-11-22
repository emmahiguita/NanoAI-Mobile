part of 'product_dialog.dart';

/// Selecciona una imagen o video de producto desde el dispositivo.
Future<String?> _pickProductMediaFile() async {
  final res = await FilePicker.pickFiles(type: FileType.media);
  if (res == null || res.files.isEmpty) return null;
  return res.files.single.path;
}

/// Selecciona múltiples imágenes o videos adicionales para la galería del producto.
Future<List<String>> _pickExtraProductMediaFiles() async {
  final res = await FilePicker.pickFiles(type: FileType.media, allowMultiple: true);
  if (res == null || res.files.isEmpty) return const [];
  return res.files.map((f) => f.path).whereType<String>().toList();
}

/// Agrega rutas sin duplicar entradas ya presentes en el borrador.
void _appendUnique(List<String> target, List<String> incoming) {
  for (final path in incoming) {
    if (!target.contains(path)) target.add(path);
  }
}

/// Selecciona archivos técnicos (`.md`, código, diagramas, mapas o PDF) para el producto.
Future<List<String>> _pickProductAttachmentFiles() async {
  final res = await FilePicker.pickFiles(type: FileType.any, allowMultiple: true);
  if (res == null || res.files.isEmpty) return const [];
  return res.files.map((f) => f.path).whereType<String>().toList();
}

/// Solicita confirmación antes de retirar el archivo adjunto de la ficha.
Future<bool> _confirmRemoveProductMedia(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Eliminar archivo'),
      content: const Text('¿Quitar la imagen o video de este producto?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Valida los campos obligatorios y construye el [BusinessProduct] resultante.
({BusinessProduct? product, String? error, String? errorField})
_validateAndBuildProduct({
  required BusinessProduct? initial,
  required String name,
  required String details,
  required String priceText,
  required String stockText,
  required String skuText,
  required String categoryText,
  required String variantsText,
  required String contactText,
  required bool isAvailable,
  required String? imagePath,
  required List<String> mediaPaths,
  required List<String> attachmentPaths,
}) {
  final trimmedName = name.trim();
  final price = int.tryParse(priceText.trim());
  final trimmedStock = stockText.trim();
  final stock = int.tryParse(trimmedStock);
  if (trimmedName.isEmpty) {
    return (
      product: null,
      error: 'El nombre del producto es obligatorio.',
      errorField: 'name',
    );
  }
  if (price == null || price < 0) {
    return (
      product: null,
      error: 'Ingresa un precio válido de 0 o más.',
      errorField: 'price',
    );
  }
  if (trimmedStock.isNotEmpty && (stock == null || stock < 0)) {
    return (
      product: null,
      error: 'Ingresa un stock válido o deja el campo vacío.',
      errorField: 'stock',
    );
  }
  final sku = skuText.trim();
  final category = categoryText.trim();
  final contact = contactText.trim();
  return (
    product: BusinessProduct(
      id: initial?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: trimmedName,
      details: details.trim(),
      price: price,
      stock: stock,
      sku: sku.isEmpty ? null : sku,
      category: category.isEmpty ? null : category,
      variants: variantsText
          .split(',')
          .map((v) => v.trim())
          .where((v) => v.isNotEmpty)
          .toList(),
      isAvailable: isAvailable,
      imagePath: imagePath,
      contact: contact.isEmpty ? null : contact,
      mediaPaths: mediaPaths,
      attachmentPaths: attachmentPaths,
      isManualEdit: true,
    ),
    error: null,
    errorField: null,
  );
}
