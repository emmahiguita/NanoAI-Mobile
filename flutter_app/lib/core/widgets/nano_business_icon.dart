// nano_business_icon.dart — Icono vectorial limpio de Nano Negocio.
// QUÉ HACE: Renderiza el icono vectorial de Nano Negocio sin fondo ni bordes opacos.
// CÓMO FUNCIONA: Despliega CupertinoIcons.briefcase adaptado al tema activo con semántica accesible.
// POR QUÉ: Elimina el fondo oscuro de nano_business_owl.webp y mantiene consistencia con el Inicio.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class NanoBusinessIcon extends StatelessWidget {
  const NanoBusinessIcon({
    super.key,
    this.size = 32,
    this.isTile = true,
  });

  final double size;
  final bool isTile;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;

    return Semantics(
      image: true,
      label: 'Nano Negocio',
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: Icon(
            CupertinoIcons.briefcase,
            size: size * 0.65,
            color: color,
          ),
        ),
      ),
    );
  }
}
