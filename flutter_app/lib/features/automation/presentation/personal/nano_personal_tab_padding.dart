import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'nano_personal_liquid_controls.dart';

/// Usa la reserva ya calculada por NanoShellBarScope para cada lista del perfil.
/// Con teclado, el Scaffold reduce el viewport y deja este margen de contenido.
EdgeInsets nanoPersonalTabPadding(BuildContext context) =>
    EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 16);

/// Sección plana sin tarjeta ni bordes para organizar bloques de Nano Personal.
class NanoPersonalM3Card extends StatelessWidget {
  const NanoPersonalM3Card({
    super.key,
    required this.children,
    this.margin = EdgeInsets.zero,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry margin;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: crossAxisAlignment,
          children: children,
        ),
      ),
    );
  }
}

/// Botón Liquid Glass alineado a la izquierda con mensaje de estado opcional.
class NanoPersonalSaveAction extends StatelessWidget {
  const NanoPersonalSaveAction({
    super.key,
    required this.saving,
    required this.label,
    required this.onPressed,
    this.status,
  });

  final bool saving;
  final String label;
  final VoidCallback? onPressed;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final hasStatus = status != null && status!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NanoGlassButton(
          onPressed: saving ? null : onPressed,
          icon: CupertinoIcons.checkmark_alt,
          label: saving ? 'Guardando…' : label,
        ),
        if (hasStatus)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(status!, style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }
}
