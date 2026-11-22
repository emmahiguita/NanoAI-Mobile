import 'package:flutter/material.dart';

/// Diálogo compacto para editar el pie de foto de un elemento de galería.
///
/// - QUÉ HACE: Permite redactar o limpiar un texto descriptivo de hasta 120
///   caracteres y devuelve el texto recortado o `null` si se cancela.
/// - POR QUÉ: Desacopla el diálogo auxiliar de `NanoPhotoLightbox` y asegura la
///   liberación determinista del `TextEditingController` en el bloque `finally`.
Future<String?> showNanoPhotoCaptionDialog(
  BuildContext context, {
  required String initialCaption,
}) async {
  final controller = TextEditingController(text: initialCaption);
  try {
    return await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pie de foto'),
        content: TextField(
          controller: controller,
          maxLength: 120,
          maxLines: 2,
          autofocus: true,
          style: const TextStyle(fontFamily: 'Inter', fontSize: 14),
          decoration: const InputDecoration(
            hintText: 'Describe esta foto o proyecto…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}
