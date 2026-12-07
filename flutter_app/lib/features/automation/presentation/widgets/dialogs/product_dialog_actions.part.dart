part of 'product_dialog.dart';

/// Permite elegir entre galería (foto/video), cámara del sistema o archivo.
Future<String?> _pickProductMediaWithSource(BuildContext context) async {
  final source = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.perm_media_outlined),
            title: const Text('Galería (Foto o Video)'),
            onTap: () => Navigator.pop(ctx, 'media'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Tomar foto con cámara'),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.folder_open_outlined),
            title: const Text('Explorar archivos'),
            onTap: () => Navigator.pop(ctx, 'any'),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  if (source == 'camera') return StoreMediaStorage.capturePhoto();
  final res = await FilePicker.pickFiles(
    type: source == 'any' ? FileType.any : FileType.media,
  );
  if (res == null || res.files.isEmpty) return null;
  return res.files.single.path;
}

/// Selecciona múltiples imágenes o videos adicionales para la galería del producto.
Future<List<String>> _pickExtraProductMediaFiles() async {
  final res = await FilePicker.pickFiles(type: FileType.media, allowMultiple: true);
  if (res == null || res.files.isEmpty) return const [];
  return res.files.map((f) => f.path).whereType<String>().toList();
}

void _appendUnique(List<String> target, List<String> incoming) {
  for (final path in incoming) {
    if (!target.contains(path)) target.add(path);
  }
}

Future<List<String>> _pickProductAttachmentFiles() async {
  final res = await FilePicker.pickFiles(type: FileType.any, allowMultiple: true);
  if (res == null || res.files.isEmpty) return const [];
  return res.files.map((f) => f.path).whereType<String>().toList();
}

Future<bool> _confirmRemoveProductMedia(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Eliminar archivo'),
      content: const Text('¿Quitar la imagen o video de esta ficha?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar')),
      ],
    ),
  );
  return confirmed == true;
}

/// Normaliza precios escritos con separadores (`$50.000`, `50,000`) y valida la ficha.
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
  required bool isService,
  required bool isBasePrice,
  required String? imagePath,
  required List<String> mediaPaths,
  required List<String> attachmentPaths,
}) {
  final trimmedName = name.trim();
  final cleanPrice = priceText.replaceAll(RegExp(r'[\$\.\,\s]'), '');
  final price = int.tryParse(cleanPrice);
  final trimmedStock = stockText.trim();
  final stock = int.tryParse(trimmedStock);
  if (trimmedName.isEmpty) {
    return (product: null, error: 'El nombre comercial es obligatorio.', errorField: 'name');
  }
  if (price == null || price < 0) {
    return (product: null, error: 'Ingresa un precio válido de 0 o más.', errorField: 'price');
  }
  if (trimmedStock.isNotEmpty && (stock == null || stock < 0)) {
    return (
      product: null,
      error: isService ? 'Ingresa cupos válidos o déjalo vacío.' : 'Ingresa un stock válido o déjalo vacío.',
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
      variants: variantsText.split(',').map((v) => v.trim()).where((v) => v.isNotEmpty).toList(),
      isAvailable: isAvailable,
      isService: isService,
      isBasePrice: isBasePrice,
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
