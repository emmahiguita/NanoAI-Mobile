// rain_eta_models.dart — Modelos de ETA de lluvia y catálogo de cámaras de cielo SIATA.
// QUÉ HACE: Define el catálogo verificado de cámaras de cielo activas del Valle de Aburrá y
//           los modelos de resultado (`RainEtaResult`, `LiveSkyCameraMatch`).
// CÓMO FUNCIONA: Almacena coordenadas reales de cada cámara FishEye HTTPS para emparejamiento
//                geográfico con la celda de lluvia más activa o próxima.
// POR QUÉ EXISTE: Separa modelos y catálogo del algoritmo de advección (< 200 líneas, SRP).
library;

/// Cámara de cielo real del SIATA con ubicación geográfica verificada.
class SiataSkyCamera {
  const SiataSkyCamera({
    required this.name,
    required this.url,
    required this.lat,
    required this.lon,
    this.kind = 'fisheye',
  });

  final String name;
  final String url;
  final double lat;
  final double lon;
  final String kind;
}

/// Catálogo de cámaras FishEye SIATA verificadas en producción HTTPS.
abstract final class SiataSkyCameraCatalog {
  static const List<SiataSkyCamera> skyCameras = [
    SiataSkyCamera(
      name: 'Torre SIATA (Medellín)',
      url: 'https://siata.gov.co/ultimasFotosCamaras/ultimacam_FishEye_SIATA.jpg',
      lat: 6.2593,
      lon: -75.5886,
    ),
    SiataSkyCamera(
      name: 'Bello',
      url: 'https://siata.gov.co/ultimasFotosCamaras/ultimacam_FishEye_Bello.jpg',
      lat: 6.3373,
      lon: -75.5579,
    ),
    SiataSkyCamera(
      name: 'Itagüí',
      url: 'https://siata.gov.co/ultimasFotosCamaras/ultimacam_FishEye_Itagui.jpg',
      lat: 6.1846,
      lon: -75.5991,
    ),
    SiataSkyCamera(
      name: 'Sabaneta',
      url: 'https://siata.gov.co/ultimasFotosCamaras/ultimacam_FishEye_Sabaneta.jpg',
      lat: 6.1515,
      lon: -75.6166,
    ),
    SiataSkyCamera(
      name: 'Aula Ambiental (Envigado)',
      url: 'https://siata.gov.co/ultimasFotosCamaras/ultimacam_FishEye_Aula_Ambiental.jpg',
      lat: 6.1705,
      lon: -75.5855,
    ),
    SiataSkyCamera(
      name: 'EAFIT Visible (Medellín Sur)',
      url: 'https://siata.gov.co/ultimasFotosCamaras/ultimacam_visible_eafit.jpg',
      lat: 6.2007,
      lon: -75.5785,
      kind: 'cielo',
    ),
  ];
}

/// Cámara en vivo seleccionada para el sector consultado o el usuario.
class LiveSkyCameraMatch {
  const LiveSkyCameraMatch({
    required this.name,
    required this.url,
    required this.ageMinutes,
    required this.contextLabel,
    this.kind = 'fisheye',
    this.distanceKm,
    this.lat,
    this.lon,
    this.bearingCardinal,
    this.barrio,
    this.visualAnalysis,
  });

  final String name;
  final String url;
  final int ageMinutes;
  final String contextLabel;
  final String kind;
  final double? distanceKm;
  final double? lat;
  final double? lon;
  final String? bearingCardinal;
  final String? barrio;
  final String? visualAnalysis;

  String get lensLabel => switch (kind) {
    'fisheye' => 'FishEye 360°',
    'capa_limite' => 'Capa límite',
    'nivel' => 'Cámara quebrada/nivel',
    'deprimido' => 'Deprimido vial',
    _ => 'Panorámica horizonte',
  };

  LiveSkyCameraMatch copyWith({String? visualAnalysis, String? barrio}) => LiveSkyCameraMatch(
    name: name,
    url: url,
    ageMinutes: ageMinutes,
    contextLabel: contextLabel,
    kind: kind,
    distanceKm: distanceKm,
    lat: lat,
    lon: lon,
    bearingCardinal: bearingCardinal,
    barrio: barrio ?? this.barrio,
    visualAnalysis: visualAnalysis ?? this.visualAnalysis,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'url': url,
    'ageMinutes': ageMinutes,
    'contextLabel': contextLabel,
    'kind': kind,
    'lensLabel': lensLabel,
    'distanceKm': distanceKm,
    'lat': lat,
    'lon': lon,
    'bearingCardinal': bearingCardinal,
    'barrio': barrio,
    'visualAnalysis': visualAnalysis,
  };
}

/// Resultado determinista del cálculo de llegada de lluvia (ETA) y sector de entrada.
class RainEtaResult {
  const RainEtaResult({
    required this.status,
    required this.summary,
    this.etaMinutes,
    this.distanceKm,
    this.rain15m,
    this.sourceStation,
    this.liveCamera,
    this.entrySector,
    this.trajectorySummary,
    this.durationMinutes,
    this.arrivalClock,
  });

  /// `raining_now`, `approaching`, `forecast_soon` o `clear`.
  final String status;
  final String summary;
  final int? etaMinutes;
  final double? distanceKm;
  final double? rain15m;
  final String? sourceStation;
  final LiveSkyCameraMatch? liveCamera;
  final String? entrySector;
  final String? trajectorySummary;
  final int? durationMinutes;
  final String? arrivalClock;

  RainEtaResult copyWith({LiveSkyCameraMatch? liveCamera}) => RainEtaResult(
    status: status,
    summary: summary,
    etaMinutes: etaMinutes,
    distanceKm: distanceKm,
    rain15m: rain15m,
    sourceStation: sourceStation,
    liveCamera: liveCamera ?? this.liveCamera,
    entrySector: entrySector,
    trajectorySummary: trajectorySummary,
    durationMinutes: durationMinutes,
    arrivalClock: arrivalClock,
  );

  Map<String, dynamic> toJson() => {
    'status': status,
    'summary': summary,
    'etaMinutes': etaMinutes,
    'distanceKm': distanceKm,
    'rain15m': rain15m,
    'sourceStation': sourceStation,
    'entrySector': entrySector,
    'trajectorySummary': trajectorySummary,
    'durationMinutes': durationMinutes,
    'arrivalClock': arrivalClock,
    'camera': liveCamera?.toJson(),
  };
}
