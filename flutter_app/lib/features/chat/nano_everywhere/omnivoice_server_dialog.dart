import 'package:flutter/material.dart';

import 'omnivoice_preference.dart';

/// Diálogo para configurar la URL de OmniVoice (USB, Wi-Fi LAN o Tailscale).
Future<void> showOmniVoiceServerDialog(
  BuildContext context,
  OmniVoicePreference preference,
) async {
  final controller = TextEditingController(text: preference.serverUrl);
  final saved = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Servidor de voz (OmniVoice)'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Usa 127.0.0.1:3900 (USB), IP local de tu PC (Wi-Fi) o IP Tailscale (datos móviles).',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'URL del servidor',
              hintText: 'http://192.168.1.50:3900',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
          child: const Text('Conectar'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (saved != null && saved.isNotEmpty) {
    await preference.setServerUrl(saved);
  }
}
