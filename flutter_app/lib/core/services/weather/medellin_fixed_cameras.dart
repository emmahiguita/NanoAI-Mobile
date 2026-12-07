// medellin_fixed_cameras.dart — Cámaras fijas oficiales que no salen en los catálogos dinámicos.
// QUÉ HACE: Añade dos URLs JPEG verificadas de Medellín (SIMM e SIATA) al mapa del valle.
// CÓMO FUNCIONA: Devuelve el mismo formato de mapa que SIATA/SIMM para `SiataLiveClient`.
// POR QUÉ EXISTE: La capa SIMM no publica `imagen2.jpg` y la API SIATA no lista Acevedo.
library;

/// Catálogo mínimo de cámaras fijas verificadas (HTTP 200, Last-Modified actual).
abstract final class MedellinFixedCameras {
  static const _cameras = [
    {
      'name': 'SIMM · Cr 54 x Cl 32a',
      'barrio': 'Medellín',
      'address': 'Cr 54 x Cl 32a',
      'lat': 6.2510,
      'lon': -75.5680,
      'url': 'https://www.medellin.gov.co/SIMM/camaras-cctv/imagen2.jpg',
      'kind': 'simm',
      'source': 'SIMM Medellín',
      'lensLabel': 'Fotografía vial oficial',
    },
    {
      'name': 'SIATA · Río Medellín Acevedo',
      'barrio': 'Medellín',
      'address': 'Río Medellín · Acevedo',
      'lat': 6.3000,
      'lon': -75.5500,
      'url': 'https://siata.gov.co/ultimasFotosCamaras/ultimacam_nivel_rio_acevedo.jpg',
      'kind': 'nivel',
      'source': 'SIATA',
      'lensLabel': 'Nivel de río',
    },
  ];

  /// Cámaras listas para el catálogo del mapa (mismo contrato que SIATA/SIMM).
  static List<Map<String, dynamic>> toWebCameras() => [
        for (final cam in _cameras)
          {
            ...cam,
            'ageMinutes': null,
          },
      ];
}
