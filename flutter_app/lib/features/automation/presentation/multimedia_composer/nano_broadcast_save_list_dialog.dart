import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// QUÉ HACE: Diálogo compacto con validación para nombrar o renombrar una lista de difusión.
///
/// CÓMO FUNCIONA:
/// - Valida que el nombre no esté vacío y libera el TextEditingController al cerrar.
Future<String?> showBroadcastListNameDialog(
  BuildContext context, {
  String initialName = '',
  int? recipientCount,
  String title = 'Guardar lista segmentada',
  String confirmLabel = 'Guardar',
}) async {
  final controller = TextEditingController(text: initialName);
  final formKey = GlobalKey<FormState>();

  try {
    return await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (recipientCount != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '$recipientCount contactos seleccionados en este segmento.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ),
              TextFormField(
                controller: controller,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 50,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Escribe un nombre para la lista'
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Nombre del segmento',
                  hintText: 'Ej. Clientes VIP, Proveedores, Equipo...',
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
                onFieldSubmitted: (_) {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.of(ctx).pop(controller.text.trim());
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (!(formKey.currentState?.validate() ?? false)) return;
              HapticFeedback.lightImpact();
              Navigator.of(ctx).pop(controller.text.trim());
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}
