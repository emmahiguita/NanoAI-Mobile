// bot_quick_action_input.dart — Resuelve selectores SAF y diálogos visuales cero-comandos.
//
// QUÉ HACE:
// Convierte acciones rápidas (`__osv_lookup__`, `__audit_password__`, `__audit_web_scope__`,
// `__pick_file__`, `__pick_dir__`, `__pick_crypto__`, `__pick_pcap__`) en comandos ejecutables
// mediante diálogos Material 3 sin que el usuario tenga que memorizar ni escribir prefijos.
//
// CÓMO FUNCIONA:
// Abre `FilePicker`, [BotOsvDialog] o un `AlertDialog` M3 con lista de dominios del Scope o
// campo protegido `obscureText: true` para contraseñas offline (< 130 líneas, SRP).
//
// POR QUÉ EXISTE:
// Permite operar el 100% del Auditor de Ciberseguridad con toques visuales en Bot Studio.
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../application/bot/bot_security_scope_store.dart';
import 'bot_osv_dialog.dart';
import 'bot_quick_action.dart';

/// Obtiene la selección explícita del dueño para las acciones visuales de Studio.
abstract final class BotQuickActionInput {
  /// Devuelve `(comando, autoRun)`; cancelar un selector devuelve `null`.
  static Future<(String, bool)?> resolve(
    BuildContext context,
    BotQuickAction action,
  ) async {
    final command = action.command;
    if (command == '__osv_lookup__') {
      final query = await BotOsvDialog.show(context);
      return query == null ? null : (query, true);
    }
    if (command == '__audit_password__') {
      final pwd = await _askPassword(context);
      return (pwd == null || pwd.isEmpty) ? null : ('clave: $pwd', true);
    }
    if (command == '__audit_web_scope__') {
      final url = await _askScopedUrl(context);
      return (url == null || url.isEmpty) ? null : ('bugs_web: $url', true);
    }
    if (command == '__pick_file__' || command == '__pick_pcap__') {
      final picked = await FilePicker.pickFiles(type: FileType.any);
      final path = picked?.files.single.path;
      if (path == null || path.isEmpty) return null;
      final prefix = command == '__pick_file__' ? 'apk' : 'pcap';
      return ('$prefix: $path', true);
    }
    if (command == '__pick_dir__' || command == '__pick_crypto__') {
      final dir = await FilePicker.getDirectoryPath();
      if (dir == null || dir.isEmpty) return null;
      final prefix = command == '__pick_dir__' ? 'secretos' : 'crypto';
      return ('$prefix: $dir', true);
    }
    return (command, action.autoRun);
  }

  static Future<String?> _askPassword(BuildContext context) async {
    final ctrl = TextEditingController();
    try {
      return await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Evaluar contraseña (offline)', style: TextStyle(fontSize: 16)),
          content: TextField(
            controller: ctrl,
            obscureText: true,
            autofocus: true,
            onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
            decoration: const InputDecoration(
              hintText: 'Escribe contraseña de prueba (no se guarda)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('Evaluar'),
            ),
          ],
        ),
      );
    } finally {
      ctrl.dispose();
    }
  }

  static Future<String?> _askScopedUrl(BuildContext context) async {
    final scope = await BotSecurityScopeStore.instance.listScope();
    if (!context.mounted) return null;
    final ctrl = TextEditingController(text: scope.isNotEmpty ? 'https://${scope.first}' : '');
    try {
      return await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Auditar sitio (OWASP + Bugs)', style: TextStyle(fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (scope.isNotEmpty) ...[
                const Text('Dominios en tu Scope:', style: TextStyle(fontSize: 12)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final host in scope)
                      ActionChip(
                        label: Text(host, style: const TextStyle(fontSize: 11.5)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(ctx).pop('https://$host'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: ctrl,
                onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
                decoration: const InputDecoration(
                  hintText: 'https://mi-sitio-autorizado.com',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('Auditar'),
            ),
          ],
        ),
      );
    } finally {
      ctrl.dispose();
    }
  }
}
