// desktop_pip_chrome.part.dart — Marco visual y controles táctiles de la miniatura PiP de Linux.
//
// QUÉ HACE:
// Renderiza el `RawImage` en tiempo real del escritorio Linux, el indicador de estado activo,
// el botón de cierre con área táctil ampliada y la insignia de restauración.
//
// POR QUÉ EXISTE:
// Aplica SRP separando el cromo visual de la lógica geométrica de `desktop_pip_view.dart` (< 199 líneas).

part of 'desktop_pip_view.dart';

class _DesktopPipCardChrome extends StatelessWidget {
  const _DesktopPipCardChrome({
    required this.frame,
    required this.accent,
    required this.onClose,
  });

  final ui.Image? frame;
  final Color accent;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF090D16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.62),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14.5),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (frame != null)
              RawImage(
                image: frame,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              )
            else
              ColoredBox(
                color: const Color(0xFF0F172A),
                child: Center(
                  child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.72),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.78),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 4,
              left: 8,
              right: 4,
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'LINUX ACTIVO',
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const Spacer(),
                  Semantics(
                    button: true,
                    label: 'Cerrar sesión remota',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onClose();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(3),
                            child: Icon(Icons.close_rounded, size: 14, color: Colors.white70),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 6,
              right: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.fullscreen_rounded, size: 11, color: Colors.black),
                      const SizedBox(width: 3),
                      Text(
                        'Ampliar',
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
