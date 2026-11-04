// whatsapp_backup_import_sheet.dart — Diálogo de importación de copias .crypt15 de WhatsApp.
// QUÉ HACE: Permite al usuario seleccionar un archivo msgstore.db.crypt15 e ingresar su clave de 64 hex.
// CÓMO FUNCIONA: Usa FilePicker, valida la clave y delega la ejecución en WhatsAppBackupService.
// POR QUÉ: Permite recuperar historial sin Root protegiendo secretos y ofreciendo feedback accesible (< 180 líneas).
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/whatsapp_backup_service.dart';

class WhatsAppBackupImportSheet extends ConsumerStatefulWidget {
  const WhatsAppBackupImportSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const WhatsAppBackupImportSheet(),
  );

  @override
  ConsumerState<WhatsAppBackupImportSheet> createState() =>
      _WhatsAppBackupImportSheetState();
}

class _WhatsAppBackupImportSheetState
    extends ConsumerState<WhatsAppBackupImportSheet> {
  final _keyController = TextEditingController();
  String? _selectedFilePath, _selectedFileName;
  bool _obscureKey = true;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _pickBackupFile() async {
    try {
      final res = await FilePicker.pickFiles(type: FileType.any);
      final file = res?.files.single;
      if (file != null && file.path != null) {
        setState(() {
          _selectedFilePath = file.path;
          _selectedFileName = file.name;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error al elegir archivo: $e')));
    }
  }

  Future<void> _startImport() async {
    final path = _selectedFilePath;
    final key = _keyController.text.trim();
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona el archivo .crypt15 primero.')),
      );
      return;
    }
    if (key.length != 64) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La clave debe tener exactamente 64 caracteres.'),
        ),
      );
      return;
    }
    await ref
        .read(whatsappBackupServiceProvider)
        .importBackup(uri: path, keyHex: key);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(whatsappBackupImportStateProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 20)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.shield_outlined,
                  color: Color(0xFF10B981),
                  size: 28,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Importar Respaldo WhatsApp',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: state.isProcessing
                      ? null
                      : () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Recupera historial antiguo desde un archivo .crypt15 usando tu clave de 64 caracteres. El descifrado se procesa 100% en tu teléfono.',
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: state.isProcessing ? null : _pickBackupFile,
              icon: const Icon(Icons.file_present_rounded),
              label: Text(
                _selectedFileName ?? 'Seleccionar msgstore.db.crypt15',
                overflow: TextOverflow.ellipsis,
              ),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _keyController,
              obscureText: _obscureKey,
              enabled: !state.isProcessing,
              maxLength: 64,
              decoration: InputDecoration(
                labelText: 'Clave de cifrado de 64 caracteres',
                border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                counterText: '${_keyController.text.trim().length}/64',
                suffixIcon: IconButton(
                  icon: Icon(_obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (state.isProcessing || state.statusMessage != null) ...[
              if (state.isProcessing) const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(
                state.statusMessage ?? '',
                style: TextStyle(
                  fontSize: 12,
                  color: state.error != null
                      ? Colors.redAccent
                      : (isDark ? Colors.white70 : Colors.black87),
                ),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: state.isProcessing ? null : _startImport,
              icon: const Icon(Icons.lock_open_rounded),
              label: Text(
                state.isProcessing ? 'Descifrando...' : 'Descifrar e Importar',
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                backgroundColor: const Color(0xFF10B981),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
