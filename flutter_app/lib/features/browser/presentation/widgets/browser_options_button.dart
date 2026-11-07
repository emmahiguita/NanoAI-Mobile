// browser_options_button.dart
// QUÉ HACE: Botón de opciones del navegador con indicador visual de sesión Google activa.
// CÓMO FUNCIONA: Muestra la inicial del usuario si la sesión está activa o icono neutral de puntos.
// POR QUÉ: Comunica al usuario que su sesión está conectada directamente desde la barra superior (< 75 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';
import '../../../account/application/account_providers.dart';
import '../../../account/presentation/google_account_provider.dart';

class BrowserOptionsButton extends ConsumerWidget {
  const BrowserOptionsButton({super.key, required this.onOpen});

  final ValueChanged<BuildContext> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = MediaQuery.orientationOf(context) == Orientation.landscape;
    final theme = Theme.of(context);
    final google = ref.watch(googleAccountProvider);
    final session = ref.watch(sessionGateProvider);
    final hasSession = (google.isConnected && google.email.isNotEmpty) ||
        (session.isAuthenticated && session.user.email.isNotEmpty);

    final email = google.email.isNotEmpty ? google.email : session.user.email;
    final name = google.displayName.isNotEmpty
        ? google.displayName
        : session.user.displayName;
    final initial = name.trim().isNotEmpty
        ? name.trim()[0].toUpperCase()
        : (email.trim().isNotEmpty ? email.trim()[0].toUpperCase() : 'G');

    return IconButton(
      tooltip: hasSession
          ? 'Sesión: $email'
          : 'Opciones del navegador',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      onPressed: () {
        HapticFeedback.selectionClick();
        onOpen(context);
      },
      icon: GlassSurface(
        interactive: false,
        hasBackdropBlur: false,
        padding: EdgeInsets.zero,
        borderWidth: hasSession ? 0.8 : 0,
        radius: 16,
        child: SizedBox.square(
          dimension: compact ? 26 : 32,
          child: hasSession
              ? Center(
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: compact ? 12 : 13.5,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                )
              : Icon(
                  Icons.more_horiz_rounded,
                  size: compact ? 17 : 19,
                  color: theme.colorScheme.onSurface,
                ),
        ),
      ),
    );
  }
}
