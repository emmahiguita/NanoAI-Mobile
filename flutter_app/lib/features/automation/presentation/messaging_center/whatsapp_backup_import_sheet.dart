// whatsapp_backup_import_sheet.dart — Diálogo de importación de copias .crypt15 de WhatsApp.
// QUÉ HACE: Permite al usuario seleccionar un archivo msgstore.db.crypt15 e ingresar su clave de 64 hex.
// CÓMO FUNCIONA: Usa FilePicker, valida la clave y delega la ejecución en WhatsAppBackupService.
// POR QUÉ: Permite recuperar historial sin Root protegiendo secretos y ofreciendo feedback accesible (< 180 líneas).
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_glass_window.dart';
import '../../application/whatsapp_backup_service.dart';

class WhatsAppBackupImportSheet extends ConsumerStatefulWidget {
  const WhatsAppBackupImportSheet({super.key});

  /// Abre la importación en la ventana flotante unificada [showNanoGlassWindow].
  static Future<void> show(BuildContext context) => showNanoGlassWindow<void>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 460),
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
      if (!mounted) return;
      final file = res?.files.single;
      if (file != null && file.path != null) {
        setState(() {
          _selectedFilePath = file.path;
          _selectedFileName = file.name;
        });
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('No se pudo seleccionar el archivo.')),
      );
    }
  }

  Future<void> _startImport() async {
    final path = _selectedFilePath;
    final key = _keyController.text.trim();
    if (path == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Selecciona el archivo .crypt15 primero.')),
      );
      return;
    }
    if (key.length != 64) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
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
    final colors = NanoThemeExtension.of(context).colors;
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: colors.success, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Importar respaldo de WhatsApp',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Recupera tu historial desde un archivo .crypt15 con tu clave de 64 caracteres. El descifrado se ejecuta de forma local en tu dispositivo.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: state.isProcessing ? null : _pickBackupFile,
            icon: const Icon(Icons.file_present_rounded, size: 18),
            label: Text(
              _selectedFileName ?? 'Seleccionar msgstore.db.crypt15',
              overflow: TextOverflow.ellipsis,
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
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
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.zero,
              ),
              counterText: '${_keyController.text.trim().length}/64',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureKey
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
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
                    ? colors.error
                    : colors.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: state.isProcessing ? null : _startImport,
            icon: const Icon(Icons.lock_open_rounded, size: 18),
            label: Text(
              state.isProcessing ? 'Descifrando...' : 'Descifrar e importar',
            ),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
