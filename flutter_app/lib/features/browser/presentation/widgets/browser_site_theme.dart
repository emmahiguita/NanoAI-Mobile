import 'package:flutter/material.dart';

import '../../infrastructure/browser_system_web_session.dart';

/// Centralizador de estilos, colores de marca y favicons de sitios web.
///
/// - ¿Qué hace?: Provee colores de identidad e iconos/favicons de sitios web frecuentes.
/// - ¿Cómo funciona?: Inspecciona la URL o dominio y mapea a una identidad visual coherente.
/// - ¿Por qué?: Elimina código duplicado entre pestañas, tarjetas de ventana y carrusel 3D (DRY).
class BrowserSiteTheme {
  BrowserSiteTheme._();

  /// Retorna un color sobrio y neutro para barras de progreso e indicadores.
  /// Se eliminaron los colores de marca saturados (rojo YouTube, verde OpenAI, etc.)
  /// que producían bordes y barras estridentes incompatibles con la estética profesional.
  static Color getSiteColor(String url) {
    return const Color(0xFF64748B);
  }

  /// Retorna el icono de marca correspondiente al servicio web.
  static IconData getBrandIcon(String url) {
    final lower = url.toLowerCase();
    final uri = Uri.tryParse(url);
    if (uri != null && BrowserSystemWebSession.isYouTube(uri))
      return Icons.play_arrow_rounded;
    if (lower.contains('google')) return Icons.search_rounded;
    if (lower.contains('deepseek') || lower.contains('deeksepp')) {
      return Icons.auto_awesome_rounded;
    }
    if (lower.contains('chatgpt') || lower.contains('openai')) {
      return Icons.smart_toy_rounded;
    }
    if (lower.contains('github')) return Icons.code_rounded;
    if (lower.contains('facebook') || lower.contains('fb.com')) {
      return Icons.public_rounded;
    }
    return Icons.language_rounded;
  }

  /// Construye un favicon profesional y compacto para la cabecera o pestaña.
  static Widget buildFavicon(
    String url, {
    Color? siteColor,
    double size = 20,
    bool isLandscape = false,
  }) {
    final lower = url.toLowerCase();
    final effectiveColor = siteColor ?? getSiteColor(url);

    final uri = Uri.tryParse(url);
    if (uri != null && BrowserSystemWebSession.isYouTube(uri)) {
      return SizedBox.square(
        dimension: size,
        child: Center(
          child: Container(
            width: size,
            height: size * 0.72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFF0033),
              borderRadius: BorderRadius.circular(size * 0.2),
            ),
            child: Icon(
              Icons.play_arrow_rounded,
              color: Colors.white,
              size: size * 0.64,
            ),
          ),
        ),
      );
    }

    if (lower.contains('google')) {
      return Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
        ),
        alignment: Alignment.center,
        child: Text(
          'G',
          style: TextStyle(
            fontSize: size * 0.6,
            fontWeight: FontWeight.w900,
            color: const Color(0xFF4285F4),
          ),
        ),
      );
    }
    if (lower.contains('deepseek') || lower.contains('deeksepp')) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.2),
          color: const Color(0xFF7C3AED),
        ),
        alignment: Alignment.center,
        child: Text(
          'D',
          style: TextStyle(
            fontSize: size * 0.55,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    }
    if (lower.contains('chatgpt') || lower.contains('openai')) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.2),
          color: const Color(0xFF10A37F),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.smart_toy_rounded,
          size: size * 0.6,
          color: Colors.white,
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: effectiveColor.withValues(alpha: 0.2),
      ),
      alignment: Alignment.center,
      child: Icon(getBrandIcon(url), size: size * 0.6, color: effectiveColor),
    );
  }
}
