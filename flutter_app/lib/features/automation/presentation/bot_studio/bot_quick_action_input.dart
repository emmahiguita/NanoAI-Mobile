import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'bot_osv_dialog.dart';
import 'bot_quick_action.dart';

/// Obtiene la selección explícita del dueño para las acciones de Studio.
abstract final class BotQuickActionInput {
  /// Devuelve el comando y si debe ejecutarse. Cancelar un selector devuelve null.
  static Future<(String, bool)?> resolve(
    BuildContext context,
    BotQuickAction action,
  ) async {
    final command = action.command;
    if (command == '__osv_lookup__') {
      final query = await BotOsvDialog.show(context);
      return query == null ? null : (query, true);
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
}
