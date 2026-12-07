// terminal_desktop_workspace.part.dart — Vista de escritorio Bento 3-col para Terminal PC (< 195 líneas).
part of 'terminal_hub_screen.dart';

/// Workspace de Terminal adaptado a PC: 3 tarjetas interactivas en fila + accesos directos rápidos.
class _TerminalDesktopWorkspace extends StatelessWidget {
  const _TerminalDesktopWorkspace({required this.destinations});

  final List<_TerminalDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = NanoThemeExtension.of(context).colors;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1360),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'ENTORNO DE EJECUCIÓN PC',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < destinations.length; i++) ...[
                    if (i > 0) const SizedBox(width: 16),
                    Expanded(
                      child: _DesktopTerminalCard(
                        destination: destinations[i],
                        colors: colors,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 20),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: colors.surfaceVariant.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.24),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.terminal_rounded, color: colors.accent, size: 20),
                          const SizedBox(width: 10),
                          Text(
                            'Acciones rápidas de desarrollador (Windows x64)',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: colors.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Abre una consola interactiva, lanza el agente Antigravity CLI o inspecciona tus bases de datos SQLite sin salir de NanoAI.',
                        style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            onPressed: () => context.push('/terminal/shell'),
                            icon: const Icon(Icons.play_arrow_rounded, size: 18),
                            label: const Text('Abrir Consola PC'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push('/terminal/shell?cmd=agy'),
                            icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                            label: const Text('Iniciar Antigravity CLI'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.push('/database'),
                            icon: const Icon(Icons.storage_rounded, size: 16),
                            label: const Text('Explorar Base de datos'),
                          ),
                        ],
                      ),
                    ],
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

class _DesktopTerminalCard extends StatefulWidget {
  const _DesktopTerminalCard({
    required this.destination,
    required this.colors,
  });

  final _TerminalDestination destination;
  final NanoColors colors;

  @override
  State<_DesktopTerminalCard> createState() => _DesktopTerminalCardState();
}

class _DesktopTerminalCardState extends State<_DesktopTerminalCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () => context.push(widget.destination.route),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.surfaceVariant.withValues(alpha: _hovered ? 0.52 : 0.30),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _hovered
                  ? c.accent.withValues(alpha: 0.65)
                  : c.outlineVariant.withValues(alpha: 0.25),
              width: _hovered ? 1.1 : 0.75,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: c.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(
                  child: NanoIcon(
                    type: widget.destination.icon,
                    color: c.accent,
                    glow: false,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.destination.title,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.destination.subtitle,
                style: TextStyle(fontFamily: 'Inter', fontSize: 12.5, height: 1.35, color: c.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
