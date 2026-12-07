// agy_account_actions.dart — Acciones reales de autenticación Google para Antigravity CLI.
//
// QUÉ HACE:
// Ejecuta login, cambio de cuenta y cierre de sesión real de Google desde
// Antigravity CLI (tanto desde comandos del terminal como desde endpoints HTTP
// del bridge local 127.0.0.1:7788).
//
// CÓMO FUNCIONA:
// - `login`: usa `authControllerProvider.notifier.continueWithGoogle()` (SDK nativo
//   o diálogo web oficial de Google) y sincroniza el correo verificado con el CLI.
// - `switch`: abre `BrowserGoogleSignInDialog.authenticate(forceAccountChooser: true)`
//   para permitir elegir o añadir otra cuenta real de Google y persistirla.
// - `logout`: limpia los archivos OAuth locales del CLI y el estado en memoria del bridge.
//
// POR QUÉ EXISTE:
// Mantiene `terminal_registry.part.dart` por debajo de 200 líneas y garantiza
// que las cuentas del CLI sean reales, verificadas y sincronizadas sin simulaciones.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../account/application/account_providers.dart';
import '../account/data/google_account_repository.dart';
import '../account/domain/account_exceptions.dart';
import '../account/presentation/google_account_provider.dart';
import '../account/presentation/widgets/browser_google_sign_in_dialog.dart';
import 'agy_bridge_server.dart';
import 'agy_session_helper.dart';

/// Ejecutor de operaciones reales de cuenta Google para Antigravity CLI.
abstract final class AgyAccountActions {
  /// Ejecuta `'login'`, `'switch'` o `'logout'` contra la autenticación real de Nano.
  static Future<AgyAccountActionResult> execute({
    required BuildContext? context,
    required String baseDir,
    required String action,
  }) async {
    switch (action) {
      case 'logout':
        final removed = AgySessionHelper.logoutAndClearSession(baseDir);
        return AgyAccountActionResult(
          ok: true,
          email: null,
          message: removed
              ? 'Sesión CLI de Google limpiada. Usa "agy login" o "agy cambiar-cuenta" para conectar otra cuenta.'
              : 'No había ninguna sesión CLI activa que cerrar.',
        );
      case 'login':
        return _signIn(context: context, baseDir: baseDir);
      case 'switch':
        return _switchAccount(baseDir: baseDir);
      default:
        return const AgyAccountActionResult(
          ok: false,
          message: 'Acción de cuenta no soportada.',
        );
    }
  }

  static Future<AgyAccountActionResult> _signIn({
    required BuildContext? context,
    required String baseDir,
  }) async {
    try {
      if (context != null && context.mounted) {
        final container = ProviderScope.containerOf(context, listen: false);
        final err = await container
            .read(authControllerProvider.notifier)
            .continueWithGoogle();
        if (err != null && err.trim().isNotEmpty) {
          return AgyAccountActionResult(ok: false, message: err);
        }
        final acc = container.read(googleAccountProvider);
        if (acc.isConnected && acc.email.trim().isNotEmpty) {
          AgySessionHelper.syncGoogleAccountSession(
            baseDir: baseDir,
            email: acc.email,
            displayName: acc.displayName,
          );
          return AgyAccountActionResult(
            ok: true,
            email: acc.email,
            message: 'Cuenta de Google conectada: ${acc.email}',
          );
        }
      }
      // Fallback directo al modal web oficial si no hay contexto montado.
      final profile = await BrowserGoogleSignInDialog.authenticate();
      await GoogleAccountRepository().saveAuthenticatedProfile(profile);
      AgySessionHelper.syncGoogleAccountSession(
        baseDir: baseDir,
        email: profile.email,
        displayName: profile.displayName,
      );
      return AgyAccountActionResult(
        ok: true,
        email: profile.email,
        message: 'Cuenta de Google conectada: ${profile.email}',
      );
    } on GoogleSignInCancelledException {
      return const AgyAccountActionResult(
        ok: false,
        message: 'Inicio de sesión con Google cancelado por el usuario.',
      );
    } catch (e) {
      return AgyAccountActionResult(
        ok: false,
        message: 'No se pudo iniciar sesión con Google: $e',
      );
    }
  }

  static Future<AgyAccountActionResult> _switchAccount({
    required String baseDir,
  }) async {
    try {
      final profile = await BrowserGoogleSignInDialog.authenticate(
        forceAccountChooser: true,
      );
      await GoogleAccountRepository().saveAuthenticatedProfile(profile);
      AgySessionHelper.syncGoogleAccountSession(
        baseDir: baseDir,
        email: profile.email,
        displayName: profile.displayName,
      );
      return AgyAccountActionResult(
        ok: true,
        email: profile.email,
        message: 'Cuenta de Google actualizada a: ${profile.email}',
      );
    } on GoogleSignInCancelledException {
      return const AgyAccountActionResult(
        ok: false,
        message: 'Cambio de cuenta cancelado por el usuario.',
      );
    } catch (e) {
      return AgyAccountActionResult(
        ok: false,
        message: 'No se pudo cambiar la cuenta de Google: $e',
      );
    }
  }
}
