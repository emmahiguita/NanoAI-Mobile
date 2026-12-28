// QUÉ: identifica las dos vistas reales del navegador (Página activa y Carrusel de pestañas).
// CÓMO: se comparte entre el coordinador, la barra superior y el botón de pestañas.
// POR QUÉ: simplifica la navegación al estándar móvil (Safari/Chrome) sin modos redundantes.

enum BrowserDisplayMode { focused, carousel3D }
