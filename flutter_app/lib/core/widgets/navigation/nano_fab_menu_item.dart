import 'package:flutter/material.dart';

/// Fila flotante con texto a la izquierda y un icono monocromo al extremo.
class NanoFabMenuItem extends StatelessWidget {
  const NanoFabMenuItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// El fondo oscuro pertenece solo al icono. La fila completa recibe el toque.
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 10),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(11),
            ),
            child: SizedBox.square(
              dimension: 32,
              child: Icon(icon, size: 20, color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}
