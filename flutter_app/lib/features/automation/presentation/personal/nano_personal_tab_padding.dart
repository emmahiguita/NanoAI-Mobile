import 'package:flutter/widgets.dart';

/// Usa la reserva ya calculada por NanoShellBarScope para cada lista del perfil.
/// Con teclado, el Scaffold reduce el viewport y deja este margen de contenido.
EdgeInsets nanoPersonalTabPadding(BuildContext context) =>
    EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 16);
