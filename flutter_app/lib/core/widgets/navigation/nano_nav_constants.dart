// nano_nav_constants.dart — Constantes dimensionales y reservas de espacio para la navegación.
// QUÉ HACE:
// Define las reservas de scroll y márgenes para que el contenido no quede solapado con el dock compacto.
//
// CÓMO FUNCIONA:
// Constantes tipadas en píxeles lógicos adaptadas al dock optimizado en vertical y horizontal.
//
// POR QUÉ:
// Centraliza la fuente de verdad geométrica de Nano AI con altura reducida y mayor espacio libre.
library;

/// Marca que ya usan la cabecera y las superficies de Nano.
const String kNanoDisplayName = 'Nano AI';

/// Reserva de espacio inferior en el scroll vertical para alojar el panel de navegación y el de escritura compactos.
const double kNanoBarScrollReserve = 124.0;

/// Reserva de espacio inferior en el scroll para dispositivos en orientación horizontal (Landscape).
const double kNanoBarScrollReserveLandscape = 110.0;

/// Separación base inferior en modo vertical.
const double kNanoDockGapPortrait = 8.0;

/// Separación base inferior en modo horizontal.
const double kNanoDockGapLandscape = 6.0;

/// Altura base del dock en estado de reposo (rowHeight 52 + 2 * verticalPadding 2).
const double kNanoInitialDockHeight = 56.0;

/// Reposo opcional para paneles secundarios.
const Duration kNanoDockIdleCollapseDelay = Duration(seconds: 5);
