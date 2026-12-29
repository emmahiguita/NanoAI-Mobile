// hong_kong_camera_network.dart — Cámaras meteorológicas oficiales de Hong Kong Observatory (HKO).
//
// QUÉ HACE:
// Expone 10 fotografías meteorológicas JPEG oficiales de HKO (sin API key, sin auth, HTTP 200
// verificado en vivo) con coordenadas WGS84 para cobertura de Asia Oriental en el mapa global.
//
// CÓMO FUNCIONA:
// Sigue exactamente el mismo contrato de `GeoNetCameraNetwork` y `IgEpnCameraNetwork`
// consumido por `GlobalCameraNetwork` (`name`, `url`, `lat`, `lon`, `kind`, `source`, `lensLabel`).
//
// POR QUÉ EXISTE:
// Amplía la red mundial real con datos oficiales HTTPS verificados (`< 60` líneas, SRP).
library;

/// Catálogo verificado de Hong Kong Observatory (HKO) con atribución oficial.
abstract final class HongKongCameraNetwork {
  static const _base = 'https://www.hko.gov.hk/wxinfo/aws/hko_mica';
  static const _source = 'Hong Kong Observatory (HKO)';
  static const _lens = 'Cámara meteorológica oficial';

  static const List<Map<String, dynamic>> _cameras = [
    {'id': 'cp1', 'file': 'latest_CP1.jpg', 'name': 'HKO · Central Pier', 'lat': 22.2889, 'lon': 114.1558},
    {'id': 'vpb', 'file': 'latest_VPB.jpg', 'name': 'HKO · Victoria Peak', 'lat': 22.2759, 'lon': 114.1455},
    {'id': 'hko', 'file': 'latest_HKO.jpg', 'name': 'HKO · Tsim Sha Tsui', 'lat': 22.3019, 'lon': 114.1742},
    {'id': 'klt', 'file': 'latest_KLT.jpg', 'name': 'HKO · Kowloon City', 'lat': 22.3161, 'lon': 114.1819},
    {'id': 'swh', 'file': 'latest_SWH.jpg', 'name': 'HKO · Sai Wan Ho', 'lat': 22.2817, 'lon': 114.2228},
    {'id': 'tpk', 'file': 'latest_TPK.jpg', 'name': 'HKO · Tai Po Kau', 'lat': 22.4426, 'lon': 114.1840},
    {'id': 'cch', 'file': 'latest_CCH.jpg', 'name': 'HKO · Cheung Chau', 'lat': 22.2011, 'lon': 114.0267},
    {'id': 'slw', 'file': 'latest_SLW.jpg', 'name': 'HKO · Sha Lo Wan', 'lat': 22.2883, 'lon': 113.9061},
    {'id': 'lfs', 'file': 'latest_LFS.jpg', 'name': 'HKO · Lau Fau Shan', 'lat': 22.4689, 'lon': 113.9836},
    {'id': 'wgl', 'file': 'latest_WGL.jpg', 'name': 'HKO · Waglan Island', 'lat': 22.1822, 'lon': 114.3033},
  ];

  /// Devuelve las 10 cámaras HKO verificadas listas para el visor global.
  static List<Map<String, dynamic>> all() => [
        for (final cam in _cameras)
          {
            'name': cam['name'],
            'url': '$_base/${cam['id']}/${cam['file']}',
            'lat': cam['lat'],
            'lon': cam['lon'],
            'kind': 'cielo',
            'source': _source,
            'lensLabel': _lens,
          },
      ];
}
