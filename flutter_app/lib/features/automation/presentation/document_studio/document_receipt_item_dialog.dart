import 'package:flutter/material.dart';

import '../../engine/intelligence/scanner/document_scanner_contracts.dart';

/// QUÉ HACE: Diálogo modal para crear, editar o eliminar un ítem de recibo/factura.
/// CÓMO FUNCIONA: Valida nombre, cantidad y precio total, recalcula el precio
///   unitario y retorna la lista actualizada de ítems sin mutar el estado original.
/// POR QUÉ EXISTE: Aplica SRP separando el formulario modal de la tarjeta de vista,
///   manteniendo `document_receipt_editor_card.dart` conciso y legible.
Future<List<ReceiptLineItem>?> showReceiptItemEditorDialog(
  BuildContext context, {
  required List<ReceiptLineItem> currentItems,
  ReceiptLineItem? existing,
}) async {
  final nameCtrl = TextEditingController(text: existing?.name ?? '');
  final qtyCtrl = TextEditingController(
    text: (existing?.quantity ?? 1).toStringAsFixed(0),
  );
  final totalCtrl = TextEditingController(
    text: existing != null ? existing.totalPrice.toStringAsFixed(2) : '',
  );

  try {
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Agregar ítem' : 'Editar ítem'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nombre', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Cantidad', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: totalCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Precio total', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          if (existing != null)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'delete'),
              child: const Text('Eliminar'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (action == 'delete' && existing != null) {
      return currentItems.where((i) => i.id != existing.id).toList();
    }
    if (action == 'save') {
      final name = nameCtrl.text.trim();
      final qty = double.tryParse(qtyCtrl.text.replaceAll(',', '.')) ?? 1;
      final total = double.tryParse(totalCtrl.text.replaceAll(',', '.')) ?? 0;
      if (name.isEmpty || qty <= 0 || total <= 0) return null;
      final unit = double.parse((total / qty).toStringAsFixed(2));
      if (existing == null) {
        return [
          ...currentItems,
          ReceiptLineItem(
            id: 'item_${DateTime.now().millisecondsSinceEpoch}',
            name: name,
            quantity: qty,
            unitPrice: unit,
            totalPrice: total,
          ),
        ];
      }
      return currentItems
          .map((i) => i.id == existing.id
              ? i.copyWith(name: name, quantity: qty, unitPrice: unit, totalPrice: total)
              : i)
          .toList();
    }
    return null;
  } finally {
    nameCtrl.dispose();
    qtyCtrl.dispose();
    totalCtrl.dispose();
  }
}
