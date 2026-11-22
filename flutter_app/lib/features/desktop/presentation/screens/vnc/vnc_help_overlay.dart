import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';

/// Superposición modal responsiva con la guía de gestos táctiles y trackpad VNC.
///
/// Usa [SingleChildScrollView] y ancho máximo acotado para evitar overflows en
/// pantallas pequeñas o modo horizontal.
class VncHelpOverlay extends StatelessWidget {
  final VoidCallback onDismiss;

  const VncHelpOverlay({super.key, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return Container(
      color: Colors.black.withValues(alpha: 0.75),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF111622),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24)],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.gesture_rounded, color: colors.chromeActive, size: 22),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Gestos del Escritorio Linux',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _helpRow(Icons.touch_app_rounded, 'Modo táctil:', 'tap y arrastre directos sobre Linux'),
                  _helpRow(Icons.touch_app_outlined, 'Clic derecho:', 'mantén presionado 650ms sin mover'),
                  _helpRow(Icons.mouse_rounded, 'Modo trackpad:', 'arrastra el cursor · tap = clic'),
                  _helpRow(Icons.pinch_rounded, 'Pellizco 2 dedos:', 'zoom anclado al foco hasta 500%'),
                  _helpRow(Icons.swipe_rounded, '2 dedos vertical:', 'rueda del ratón (scroll)'),
                  _helpRow(Icons.pan_tool_alt_rounded, 'Modo Pan:', 'desplazar la vista con 1 dedo'),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onDismiss,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Entendido'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.chromeActive,
                        foregroundColor: Colors.black,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _helpRow(IconData icon, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.white.withValues(alpha: 0.7)),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  height: 1.35,
                  color: Colors.white.withValues(alpha: 0.55),
                ),
                children: [
                  TextSpan(
                    text: '$title ',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  TextSpan(text: desc),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
