import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../../application/account_providers.dart';
import '../../infrastructure/google_drive_backup_service.dart';
import '../../infrastructure/google_email_backup_service.dart';
import '../google_account_provider.dart';
import 'google_sign_in_sheet.dart';
import 'nano_account_section.dart';
import 'nano_account_tile.dart';

/// QUÉ HACE:
/// Sección de `Cuenta de Google` dentro de `Mi cuenta`: permite conectar o cambiar
/// la cuenta de Google activa, respaldar el historial en Google Drive y enviar
/// una copia de seguridad al correo electrónico del usuario.
///
/// CÓMO FUNCIONA:
/// - Observa `googleAccountProvider` para reflejar el estado real de conexión.
/// - Delega la autenticación OAuth a `authControllerProvider` o al selector
///   flotante `GoogleSignInSheet`.
/// - Utiliza `CupertinoIcons` en coherencia con el sistema iconográfico de `Mi perfil`.
///
/// POR QUÉ:
/// Unifica la identidad Google con los servicios de respaldo y mantiene una sola
/// familia de iconos limpia (< 199 líneas).
class GoogleAccountSection extends ConsumerStatefulWidget {
  const GoogleAccountSection({super.key});

  @override
  ConsumerState<GoogleAccountSection> createState() =>
      _GoogleAccountSectionState();
}

class _GoogleAccountSectionState extends ConsumerState<GoogleAccountSection> {
  bool _busy = false;

  /// Muestra un mensaje informativo en la barra inferior si el widget sigue montado.
  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// Abre el selector de cuenta de Google o sincroniza la sesión existente.
  Future<void> _choose() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final identity = ref.read(googleAccountProvider);
      if (!identity.isConnected) {
        final error = await ref
            .read(authControllerProvider.notifier)
            .continueWithGoogle();
        if (error == null) {
          _notify('Sesión de Google detectada y sincronizada.');
        }
        return;
      }
      final result = await GoogleSignInSheet.show(context);
      if (result == true) _notify('Sesión de Google actualizada.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Ejecuta el respaldo del historial de chat hacia Google Drive.
  Future<void> _backupToDrive() async {
    setState(() => _busy = true);
    try {
      final result = await GoogleDriveBackupService().backupChatHistory();
      _notify(
        result != null
            ? 'Copia guardada exitosamente en Google Drive.'
            : 'No se pudo completar el respaldo en Drive.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Envía el archivo local `chat_history.json` como adjunto al correo [email].
  Future<void> _sendEmailBackup(String email) async {
    setState(() => _busy = true);
    try {
      final dir = await getApplicationDocumentsDirectory();
      final chatFile = File('${dir.path}/chat_history.json');
      final stamp = DateTime.now().toString().split('.').first;
      final result = await GoogleEmailBackupService().sendBackup(
        targetEmail: email,
        subject: 'Copia de seguridad Nano AI ($stamp)',
        messageBody:
            'Adjunto encontrarás la copia de seguridad de tu historial de Nano AI.',
        attachmentFile: await chatFile.exists() ? chatFile : null,
      );
      _notify(
        result
            ? 'Respaldo despachado a $email.'
            : 'No se pudo despachar el respaldo.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Construye la tarjeta de estado de Google y las opciones de sincronización.
  @override
  Widget build(BuildContext context) {
    final identity = ref.watch(googleAccountProvider);
    final google = identity.isConnected;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NanoAccountSection(
          title: 'Acceso con Google',
          children: [
            NanoAccountTile(
              icon: google
                  ? CupertinoIcons.checkmark_shield
                  : CupertinoIcons.person_crop_circle,
              title: google
                  ? (identity.displayName.trim().isEmpty
                        ? 'Cuenta de Google'
                        : identity.displayName)
                  : 'Usar Google para acceder',
              subtitle: google
                  ? identity.email
                  : 'Elige tu cuenta con el selector de Google.',
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy ? null : _choose,
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(CupertinoIcons.person_crop_circle, size: 19),
          label: Text(
            _busy
                ? 'Procesando...'
                : google
                ? 'Elegir otra cuenta de Google'
                : 'Continuar con Google',
          ),
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 46),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
        if (google) ...[
          const SizedBox(height: 16),
          NanoAccountSection(
            title: 'Sincronización y servicios',
            children: [
              NanoAccountTile(
                icon: CupertinoIcons.cloud_upload,
                title: 'Respaldo en Google Drive',
                subtitle: 'Guardar copia de seguridad en la nube',
                onTap: _busy ? null : _backupToDrive,
              ),
              NanoAccountTile(
                icon: CupertinoIcons.mail,
                title: 'Enviar copia a mi correo',
                subtitle: identity.email,
                onTap: _busy ? null : () => _sendEmailBackup(identity.email),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Tu cuenta de Google conecta la identidad, el navegador integrado, '
          'Google Sheets y el respaldo en la nube con privacidad en tu dispositivo.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}
