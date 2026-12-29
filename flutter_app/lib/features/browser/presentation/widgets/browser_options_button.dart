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

    return IconButton(
      tooltip: hasSession
          ? 'Sesión: $email'
          : 'Opciones del navegador',
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 32, height: 40),
      onPressed: () {
        HapticFeedback.selectionClick();
        onOpen(context);
      },
      icon: GlassSurface(
        interactive: false,
        hasBackdropBlur: false,
        padding: EdgeInsets.zero,
        borderWidth: 0,
        radius: 12,
        child: SizedBox.square(
          dimension: compact ? 22 : 24,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.more_horiz_rounded,
                size: compact ? 14 : 15,
                color: theme.colorScheme.onSurface,
              ),
              if (hasSession)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: theme.brightness == Brightness.dark
                          ? const Color(0xFF34D399)
                          : const Color(0xFF15803D),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
