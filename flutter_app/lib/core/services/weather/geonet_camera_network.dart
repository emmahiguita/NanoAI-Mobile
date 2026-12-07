// geonet_camera_network.dart — Cámaras oficiales de volcanes de GeoNet (Nueva Zelanda).
// QUÉ HACE: Expone imágenes JPEG oficiales de GeoNet y sus coordenadas para el mapa.
// CÓMO FUNCIONA: Usa el patrón documentado images.geonet.org.nz/volcano/cameras/latest/<id>.jpg.
// POR QUÉ EXISTE: Cobertura volcánica internacional sin scraping, tokens ni proxies (< 199L).
library;

/// Catálogo verificado de GeoNet/GNS Science con atribución.
abstract final class GeoNetCameraNetwork {
  static const _base = 'https://images.geonet.org.nz/volcano/cameras/latest';
  static const _source = 'GeoNet · GNS Science';
  static const _lens = 'Volcán · cámara GeoNet';

  static const List<Map<String, dynamic>> _cameras = [
    {'id': 'raoulisland', 'name': 'Rangitāhua/Raoul Island', 'lat': -29.27, 'lon': -177.92},
    {'id': 'tekaha', 'name': 'Te Kaha', 'lat': -37.74, 'lon': 177.69},
    {'id': 'whakatane', 'name': 'Whakatāne', 'lat': -37.95, 'lon': 177.00},
    {'id': 'tongariro', 'name': 'Tongariro', 'lat': -39.13, 'lon': 175.65},
    {'id': 'tongarirotemaaricrater', 'name': 'Tongariro Te Maari Crater', 'lat': -39.11, 'lon': 175.66},
    {'id': 'ruapehunorth', 'name': 'Ruapehu North', 'lat': -39.28, 'lon': 175.57},
    {'id': 'ngauruhoe', 'name': 'Ngauruhoe', 'lat': -39.15, 'lon': 175.63},
    {'id': 'ruapehueast', 'name': 'Ruapehu East', 'lat': -39.28, 'lon': 175.58},
    {'id': 'ngauruhoetongariro', 'name': 'Ngauruhoe & Tongariro', 'lat': -39.15, 'lon': 175.64},
    {'id': 'ruapehusouth', 'name': 'Ruapehu South', 'lat': -39.29, 'lon': 175.57},
    {'id': 'taranaki', 'name': 'Taranaki Maunga', 'lat': -39.29, 'lon': 174.06},
  ];

  /// Devuelve todas las cámaras GeoNet listas para el mapa.
  static List<Map<String, dynamic>> all() => [
        for (final cam in _cameras)
          {
            'name': cam['name'],
            'url': '$_base/${cam['id']}.jpg',
            'lat': cam['lat'],
            'lon': cam['lon'],
            'kind': 'cielo',
            'source': _source,
            'lensLabel': _lens,
          },
      ];
}
