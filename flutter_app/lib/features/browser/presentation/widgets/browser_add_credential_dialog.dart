import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/features/browser/application/browser_credential_notifier.dart';

/// Diálogo modal para agregar manualmente credenciales a la bóveda cifrada.
///
/// Principio SOLID: Responsabilidad Única (SRP) - Gestión exclusiva del formulario
/// de inserción manual de credenciales con validación previa de campos.
class BrowserAddCredentialDialog extends ConsumerStatefulWidget {
  final String? initialDomain;

  const BrowserAddCredentialDialog({super.key, this.initialDomain});

  static Future<void> show(BuildContext context, {String? initialDomain}) {
    return showDialog(
      context: context,
      builder: (_) => BrowserAddCredentialDialog(initialDomain: initialDomain),
    );
  }

  @override
  ConsumerState<BrowserAddCredentialDialog> createState() =>
      _BrowserAddCredentialDialogState();
}

class _BrowserAddCredentialDialogState
    extends ConsumerState<BrowserAddCredentialDialog> {
  late final TextEditingController _domainCtrl;
  final TextEditingController _userCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _domainCtrl = TextEditingController(text: widget.initialDomain ?? '');
  }

  @override
  void dispose() {
    _domainCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _onSave() {
    final domain = _domainCtrl.text.trim();
    final user = _userCtrl.text.trim();
    final pass = _passCtrl.text;

    // Validación estricta: ningún campo debe estar vacío
    if (domain.isEmpty || user.isEmpty || pass.isEmpty) return;

    // Guardado reactivo en la bóveda cifrada HMAC-SHA256
    ref.read(browserCredentialProvider.notifier).saveCredential(
          domain: domain,
          username: user,
          password: pass,
        );

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Credencial guardada en la bóveda cifrada'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.4),
          width: 1.0,
        ),
      ),
      title: Row(
        children: [
          Icon(CupertinoIcons.shield, color: scheme.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Guardar nueva credencial',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _domainCtrl,
              style: TextStyle(color: scheme.onSurface, fontSize: 13),
              decoration: const InputDecoration(
                labelText: 'Dominio o sitio web',
                hintText: 'ej. google.com',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _userCtrl,
              style: TextStyle(color: scheme.onSurface, fontSize: 13),
              decoration: const InputDecoration(
                labelText: 'Usuario o correo electrónico',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passCtrl,
              obscureText: _obscurePassword,
              style: TextStyle(color: scheme.onSurface, fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Contraseña',
                border: const OutlineInputBorder(
                  borderRadius: BorderRadius.zero,
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? CupertinoIcons.eye_slash
                        : CupertinoIcons.eye,
                    color: scheme.onSurfaceVariant,
                    size: 18,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _onSave,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
