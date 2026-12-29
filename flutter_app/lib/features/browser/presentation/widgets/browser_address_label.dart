// QUÉ: Etiqueta y distintivos de seguridad HTTP/HTTPS para la barra de dirección.
// CÓMO: Renderiza indicador de candado/alerta y host con chip 'http://' en conexiones inseguras.
// POR QUÉ: Extraído de BrowserAddressField para respetar el límite estricto de 200 líneas (< 100 líneas).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'browser_address_formatter.dart';

class BrowserAddressLabel extends StatelessWidget {
  final BrowserAddressSecurityInfo info;
  final bool isDark;

  const BrowserAddressLabel({
    super.key,
    required this.info,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (info.displayHost.isEmpty) {
      return Text(
        'Buscar o ingresar dirección web',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13.5,
          color: scheme.onSurfaceVariant.withValues(alpha: 0.78),
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (info.isInsecureHttp) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                width: 0.7,
              ),
            ),
            child: Text(
              'http://',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
              ),
            ),
          ),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            info.displayHost,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.25,
              color: scheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }

  /// Genera el icono de seguridad según el estado HTTPS/HTTP o edición.
  static Widget buildIcon({
    required bool isEditing,
    required BrowserAddressSecurityInfo info,
    required Color activeColor,
    required bool isDark,
  }) {
    if (isEditing) {
      return Icon(CupertinoIcons.search, size: 15, color: activeColor);
    }
    if (info.isInsecureHttp) {
      return const Icon(
        CupertinoIcons.exclamationmark_triangle_fill,
        size: 14.5,
        color: Color(0xFFF59E0B),
      );
    }
    if (info.isSecure) {
      return Icon(CupertinoIcons.lock_fill, size: 12, color: activeColor);
    }
    return Icon(
      CupertinoIcons.globe,
      size: 14,
      color: isDark ? Colors.white60 : Colors.black45,
    );
  }

  /// Construye la decoración sin bordes internos para el campo de edición de URL.
  static InputDecoration buildInputDecoration({required bool isDark}) {
    return InputDecoration(
      hintText: 'Buscar o ingresar dirección web',
      hintStyle: TextStyle(
        fontSize: 13.5,
        color: isDark ? Colors.white38 : Colors.black38,
      ),
      isCollapsed: true,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      contentPadding: EdgeInsets.zero,
    );
  }

  /// Construye el botón compacto para limpiar el texto de la barra de dirección.
  static Widget buildClearButton({
    required bool isDark,
    required VoidCallback onClear,
  }) {
    return IconButton(
      tooltip: 'Borrar dirección',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      icon: Icon(
        CupertinoIcons.clear_circled_solid,
        size: 17,
        color: isDark ? Colors.white54 : Colors.black45,
      ),
      onPressed: onClear,
    );
  }
}
