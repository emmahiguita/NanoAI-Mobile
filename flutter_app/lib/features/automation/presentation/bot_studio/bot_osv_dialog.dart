import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../engine/bot/bot_osv_lookup.dart';

/// El dueño revisa la dependencia y el destino antes de consultar el catálogo.
class BotOsvDialog extends StatefulWidget {
  const BotOsvDialog({super.key});

  /// Devuelve la instrucción únicamente cuando el dueño pulsa Consultar.
  static Future<String?> show(BuildContext context) =>
      showNanoGlassWindow<String>(
        context: context,
        constraints: const BoxConstraints(maxWidth: 440),
        builder: (_) => const BotOsvDialog(),
      );

  @override
  State<BotOsvDialog> createState() => _BotOsvDialogState();
}

class _BotOsvDialogState extends State<BotOsvDialog> {
  var _ecosystem = BotOsvLookup.ecosystems.first;
  var _name = '';
  var _version = '';

  /// Utiliza la misma validación que el motor para habilitar el envío.
  @override
  Widget build(BuildContext context) {
    final valid = BotOsvLookup.valid(_ecosystem, _name, _version);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Consultar avisos OSV',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Al consultar, se enviarán estos tres datos a api.osv.dev.',
          ),
          DropdownButtonFormField<String>(
            initialValue: _ecosystem,
            decoration: const InputDecoration(labelText: 'Ecosistema'),
            items: BotOsvLookup.ecosystems
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (e) {
              if (e != null) setState(() => _ecosystem = e);
            },
          ),
          TextField(
            decoration: const InputDecoration(labelText: 'Nombre del paquete'),
            autocorrect: false,
            textInputAction: TextInputAction.next,
            onChanged: (v) => setState(() => _name = v.trim()),
          ),
          TextField(
            decoration: const InputDecoration(labelText: 'Versión exacta'),
            autocorrect: false,
            onChanged: (v) => setState(() => _version = v.trim()),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: valid
                    ? () => Navigator.pop(
                        context,
                        'osv: $_ecosystem $_name $_version',
                      )
                    : null,
                child: const Text('Consultar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
