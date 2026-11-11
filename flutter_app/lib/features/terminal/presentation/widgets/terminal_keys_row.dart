import 'package:flutter/material.dart';

/// Barra de controles táctiles rápidos en español para operar Antigravity CLI (`agy`)
/// y procesos interactivos PTY (confirmación, navegación, desplazamiento de páginas,
/// cambio de modelo, limpieza de chat y señales de control).
class TerminalKeysRow extends StatelessWidget {
  final ValueChanged<List<int>> onWriteBytes;

  const TerminalKeysRow({super.key, required this.onWriteBytes});

  static const List<(String, List<int>)> _keys = [
    ('Iniciar agy', [97, 103, 121, 13]),
    ('Enter', [13]),
    ('Continuar', [27, 91, 66, 27, 91, 67, 13]),
    ('↓', [27, 91, 66]),
    ('↑', [27, 91, 65]),
    ('→', [27, 91, 67]),
    ('←', [27, 91, 68]),
    ('Desplazar ↓', [27, 91, 49, 59, 50, 66]),
    ('Desplazar ↑', [27, 91, 49, 59, 50, 65]),
    ('Modelos', [47, 109, 111, 100, 101, 108, 13]),
    ('Limpiar', [47, 99, 108, 101, 97, 114, 13]),
    ('Tab', [9]),
    ('Esc', [27]),
    ('Ctrl+C', [3]),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        itemCount: _keys.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final item = _keys[index];
          final highlight =
              item.$1 == 'Iniciar agy' || item.$1 == 'Continuar';
          return ActionChip(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            backgroundColor: highlight
                ? scheme.primaryContainer
                : scheme.surfaceContainerHigh,
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
              color: highlight
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
            label: Text(item.$1),
            onPressed: () => onWriteBytes(item.$2),
          );
        },
      ),
    );
  }
}
