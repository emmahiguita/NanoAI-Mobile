// igepn_camera_network.dart — Cámaras oficiales del IG-EPN (volcán Cotopaxi, Ecuador).
// QUÉ HACE: Expone las imágenes WebP oficiales del IG-EPN con coordenadas aproximadas.
// CÓMO FUNCIONA: Usa los assets documentados en apps2.igepn.edu.ec/IG/webcams.
// POR QUÉ EXISTE: Cobertura volcánica de Ecuador sin scraping ni proxies (< 199L).
library;

/// Catálogo verificado del Instituto Geofísico EPN con atribución.
abstract final class IgEpnCameraNetwork {
  static const _base = 'https://apps2.igepn.edu.ec/IG/webcams';
  static const _source = 'IG-EPN';
  static const _lens = 'Volcán Cotopaxi · cámara IG-EPN';

  static const List<Map<String, dynamic>> _cameras = [
    {'id': 'SNCHLG_HD', 'name': 'Sincholagua', 'lat': -0.55, 'lon': -78.35},
    {'id': 'LASSCM_HD', 'name': 'Lasso', 'lat': -0.78, 'lon': -78.55},
    {'id': 'RUMH_VIS_HD', 'name': 'Rumiñahui (Visual)', 'lat': -0.63, 'lon': -78.43},
    {'id': 'RUMH_IR_HD', 'name': 'Rumiñahui (IR)', 'lat': -0.63, 'lon': -78.43},
    {'id': 'LMERCD_HD', 'name': 'La Merced', 'lat': -0.70, 'lon': -78.50},
    {'id': 'TAMCAM_HD', 'name': 'Tambo', 'lat': -0.90, 'lon': -78.40},
    {'id': 'putz_VIS_HD', 'name': 'Putzalahua (Visual)', 'lat': -0.60, 'lon': -78.50},
    {'id': 'putz_IR_HD', 'name': 'Putzalahua (IR)', 'lat': -0.60, 'lon': -78.50},
    {'id': 'BRALTA_QBD_HD', 'name': 'Barranca Alta (quebrada)', 'lat': -0.65, 'lon': -78.45},
    {'id': 'CLLDNS_HD', 'name': 'Callo Donoso', 'lat': -0.70, 'lon': -78.50},
  ];

  /// Devuelve todas las cámaras IG-EPN listas para el mapa.
  static List<Map<String, dynamic>> all() => [
        for (final cam in _cameras)
          {
            'name': cam['name'],
            'url': '$_base/${cam['id']}.webp',
            'lat': cam['lat'],
            'lon': cam['lon'],
            'kind': 'cielo',
            'source': _source,
            'lensLabel': _lens,
          },
      ];
}
