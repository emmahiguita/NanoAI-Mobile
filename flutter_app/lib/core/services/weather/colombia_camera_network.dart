// colombia_camera_network.dart — Red nacional verificada de cámaras públicas en vivo de Colombia.
// QUÉ HACE: Expone 40 cámaras públicas verificadas HTTP 200 sin token en Colombia:
//           Parques Nacionales/Reservas (SGC: Los Nevados, Galeras, Azufral, Huila, Puracé, Doña Juana),
//           estaciones ambientales/incendios/térmicas/ríos (SIATA) y urbanas (Bogotá + El Poblado).
// CÓMO FUNCIONA: Filtra por distancia Haversine (<= 320 km) respecto a `(lat, lon)` y devuelve
//                el mismo formato GeoJSON/WebView usado por SIATA y `GlobalCameraNetwork`.
// POR QUÉ EXISTE: Amplía la cobertura real de cámaras de parques, ambiente y clima en Colombia (< 150 líneas).
library;

import 'rain_eta_calculator.dart';

typedef _CoCam = ({
  String name,
  String barrio,
  String url,
  String? videoUrl,
  double lat,
  double lon,
  String kind,
  String source,
  String lensLabel,
});

/// Catálogo verificado HTTP 200 de cámaras públicas activas en Colombia.
abstract final class ColombiaCameraNetwork {
  static const _ovsm = 'https://amenazas.sgc.gov.co/ovsm';
  static const _ovspa = 'https://amenazas.sgc.gov.co/ovspa/camaras';
  static const _pop = 'https://amenazas.sgc.gov.co/popayan/webcams';
  static const _siata = 'https://siata.gov.co/ultimasFotosCamaras';
  static const _windy = 'https://imgproxy.windy.com/_/full/plain/current';

  static const List<_CoCam> _catalog = [
    // Bogotá D.C.
    (name: 'Bogotá · Teusaquillo Sur', barrio: 'Teusaquillo, Bogotá D.C.', url: '$_windy/1793906875/original.jpg', videoUrl: null, lat: 4.6309, lon: -74.0686, kind: 'cielo', source: 'Windy/OpenCCTV', lensLabel: 'Panorámica Bogotá'),
    (name: 'Bogotá Norte · Av. Cra 9 (Cll 164)', barrio: 'Usaquén, Bogotá D.C.', url: '$_windy/1793906875/original.jpg', videoUrl: 'https://www.youtube.com/watch?v=RffSLJ-aRJU', lat: 4.7420, lon: -74.0288, kind: 'video', source: 'YouTube Live', lensLabel: 'PTZ en vivo 24/7'),
    // Antioquia — Reservas ambientales, parques, incendios, térmica, laderas y ríos (SIATA + Windy)
    (name: 'Jardín Botánico Medellín · Visible', barrio: 'Jardín Botánico, Medellín', url: '$_siata/ultimacam_visible_jardin_botanico_oriente.jpg', videoUrl: null, lat: 6.2704, lon: -75.5637, kind: 'cielo', source: 'SIATA Reserva', lensLabel: 'Reserva ambiental visible'),
    (name: 'Jardín Botánico Medellín · Térmica', barrio: 'Jardín Botánico, Medellín', url: '$_siata/ultimacam_termica_jardin_botanico_orientete.jpg', videoUrl: null, lat: 6.2706, lon: -75.5635, kind: 'cielo', source: 'SIATA Reserva', lensLabel: 'Reserva ambiental térmica'),
    (name: 'Cerro Tres Cruces · Incendios', barrio: 'Parque Cerro Tres Cruces, Medellín', url: '$_siata/ultimacam_incendio_cerro_tres_cruces.jpg', videoUrl: null, lat: 6.2290, lon: -75.6115, kind: 'cielo', source: 'SIATA Ambiental', lensLabel: 'Monitoreo incendios parque'),
    (name: 'Cerro Tres Cruces · Térmica', barrio: 'Parque Cerro Tres Cruces, Medellín', url: '$_siata/ultimacam_termica_tres_cruces.jpg', videoUrl: null, lat: 6.2292, lon: -75.6112, kind: 'cielo', source: 'SIATA Térmica', lensLabel: 'Cámara térmica parque'),
    (name: 'Parque de las Aguas · Sur', barrio: 'Parque de las Aguas, Barbosa', url: '$_siata/ultimacam_incendio_parque_de_las_aguas_sur.jpg', videoUrl: null, lat: 6.4185, lon: -75.3820, kind: 'cielo', source: 'SIATA Reserva', lensLabel: 'Monitoreo parque ambiental'),
    (name: 'Parque de las Aguas · Norte IR', barrio: 'Parque de las Aguas, Barbosa', url: '$_siata/ultimacam_termica_parque_de_las_aguas_norte.jpg', videoUrl: null, lat: 6.4190, lon: -75.3815, kind: 'cielo', source: 'SIATA Térmica', lensLabel: 'Térmica parque ambiental'),
    (name: 'Parque Tres Aguas · Oriente', barrio: 'Reserva Tres Aguas, Caldas', url: '$_siata/ultimacam_incendio_parque_3_aguas_oriente.jpg', videoUrl: null, lat: 6.0885, lon: -75.6350, kind: 'cielo', source: 'SIATA Reserva', lensLabel: 'Bosque protector oriente'),
    (name: 'Parque Tres Aguas · Noroccidente', barrio: 'Reserva Tres Aguas, Caldas', url: '$_siata/ultimacam_incendio_parque_3_aguas_noroccidente.jpg', videoUrl: null, lat: 6.0890, lon: -75.6360, kind: 'cielo', source: 'SIATA Reserva', lensLabel: 'Bosque protector noroccidente'),
    (name: 'Cerro Tasajera · Visible', barrio: 'Cerro Tasajera, Barbosa', url: '$_siata/ultimacam_incendios_tasajera_visible.jpg', videoUrl: null, lat: 6.3562, lon: -75.5278, kind: 'cielo', source: 'SIATA Ambiental', lensLabel: 'Monitoreo cerro visible'),
    (name: 'Cerro Tasajera · Térmica Incendios', barrio: 'Cerro Tasajera, Copacabana', url: '$_siata/ultimacam_incendios_tasajera_termica.jpg', videoUrl: null, lat: 6.3560, lon: -75.5280, kind: 'cielo', source: 'SIATA Térmica', lensLabel: 'Cámara térmica incendios'),
    (name: 'Mirador La Cuesta · Suroccidente', barrio: 'Valle de Aburrá, Antioquia', url: '$_siata/ultimacam_incendio_mirador_la_cuesta_suroccidente.jpg', videoUrl: null, lat: 6.2150, lon: -75.6250, kind: 'cielo', source: 'SIATA Ambiental', lensLabel: 'Monitoreo ladera / reserva'),
    (name: 'Deslizamiento Las Salinas · Ladera', barrio: 'Caldas, Antioquia', url: '$_siata/ultimacam_deslizamiento_las_salinas_caldas.jpg', videoUrl: null, lat: 6.0483, lon: -75.6626, kind: 'nivel', source: 'SIATA Ambiental', lensLabel: 'Monitoreo ladera / clima'),
    (name: 'Río Medellín · Nivel Isaza', barrio: 'Barbosa, Antioquia', url: '$_siata/ultimacam_nivel_rio_medellin_isaza.jpg', videoUrl: null, lat: 6.4390, lon: -75.4085, kind: 'nivel', source: 'SIATA Ambiental', lensLabel: 'Nivel río Medellín'),
    (name: 'Río Medellín · Nivel El Hatillo', barrio: 'Barbosa, Antioquia', url: '$_siata/ultimacam_nivel_el_hatillo.jpg', videoUrl: null, lat: 6.4125, lon: -75.3940, kind: 'nivel', source: 'SIATA Ambiental', lensLabel: 'Nivel río Medellín'),
    (name: 'Quebrada La Molinal · La Holanda', barrio: 'Girardota, Antioquia', url: '$_siata/ultimacam_nivel_molinal_la_holanda.jpg', videoUrl: null, lat: 6.3790, lon: -75.4475, kind: 'nivel', source: 'SIATA Ambiental', lensLabel: 'Nivel quebrada'),
    (name: 'Quebrada El Limonar', barrio: 'Copacabana, Antioquia', url: '$_siata/ultimacam_nivel_el_limonar.jpg', videoUrl: null, lat: 6.3510, lon: -75.5100, kind: 'nivel', source: 'SIATA Ambiental', lensLabel: 'Nivel quebrada'),
    (name: 'Quebrada La López', barrio: 'Valle de Aburrá, Antioquia', url: '$_siata/ultimacam_nivel_quebrada_la_lopez.jpg', videoUrl: null, lat: 6.3320, lon: -75.5450, kind: 'nivel', source: 'SIATA Ambiental', lensLabel: 'Nivel quebrada'),
    (name: 'Quebrada Primavera', barrio: 'Caldas, Antioquia', url: '$_siata/ultimacam_nivel_primavera.jpg', videoUrl: null, lat: 6.0910, lon: -75.6360, kind: 'nivel', source: 'SIATA Ambiental', lensLabel: 'Nivel quebrada'),
    (name: 'EAFIT · Cámara Térmica Cielo', barrio: 'El Poblado, Medellín', url: '$_siata/ultimacam_termica_eafit.jpg', videoUrl: null, lat: 6.2017, lon: -75.5784, kind: 'cielo', source: 'SIATA Térmica', lensLabel: 'Térmica atmosférica'),
    (name: 'Viva Envigado · Térmica Sur', barrio: 'Envigado, Antioquia', url: '$_siata/ultimacam_termica_viva_envigado.jpg', videoUrl: null, lat: 6.1769, lon: -75.5911, kind: 'cielo', source: 'SIATA Térmica', lensLabel: 'Térmica atmosférica'),
    (name: 'El Poblado · Cerro Verde (Windy)', barrio: 'Comuna 14 El Poblado, Medellín', url: '$_windy/1793901485/original.jpg', videoUrl: null, lat: 6.1991, lon: -75.5403, kind: 'cielo', source: 'Windy/SIATA', lensLabel: 'Panorámica parque/cerro'),
    (name: 'El Poblado · Panorámica Sur (Windy)', barrio: 'Comuna 14 El Poblado, Medellín', url: '$_windy/1793901486/original.jpg', videoUrl: null, lat: 6.1970, lon: -75.5430, kind: 'cielo', source: 'Windy Webcams', lensLabel: 'Panorámica valle'),
    // PNN Los Nevados y Tolima (SGC OVSM)
    (name: 'PNN Los Nevados · Ruiz OVSM', barrio: 'Manizales, Caldas', url: '$_ovsm/camip-ovsm/vnr03-2.jpg', videoUrl: 'https://www.youtube.com/live/nG3PLwciH2A', lat: 5.0715, lon: -75.5244, kind: 'video', source: 'SGC · PNN Los Nevados', lensLabel: 'Vídeo SGC 24/7 · sensor térmico'),
    (name: 'Cerro Machín · Anillo', barrio: 'Ibagué / Cajamarca, Tolima', url: '$_ovsm/camip-anillo/vcm02-1.jpg', videoUrl: null, lat: 4.4853, lon: -75.3980, kind: 'cielo', source: 'SGC OVSM', lensLabel: 'Bosque andino / volcán'),
    (name: 'PNN Los Nevados · Cerro Gualí', barrio: 'Herveo, Tolima', url: '$_ovsm/camip-guali/vnr01-2.jpg', videoUrl: null, lat: 4.9521, lon: -75.3510, kind: 'cielo', source: 'SGC · PNN Los Nevados', lensLabel: 'Alta montaña / páramo'),
    (name: 'PNN Los Nevados · Piraña Azufrado', barrio: 'Villahermosa, Tolima', url: '$_ovsm/camip-pirana/vnr02-2.jpg', videoUrl: null, lat: 4.9030, lon: -75.2830, kind: 'cielo', source: 'SGC · PNN Los Nevados', lensLabel: 'Cañón Azufrado'),
    (name: 'PNN Los Nevados · Sector Azufrado', barrio: 'Villahermosa, Tolima', url: '$_ovsm/camip-azufrado/vnr04-2.jpg', videoUrl: null, lat: 4.9120, lon: -75.3140, kind: 'cielo', source: 'SGC · PNN Los Nevados', lensLabel: 'Panorámica páramo'),
    (name: 'PNN Los Nevados · Balcones', barrio: 'Río Molinos, Caldas', url: '$_ovsm/camip-balcones/vnr05-2.jpg', videoUrl: null, lat: 4.9080, lon: -75.3420, kind: 'cielo', source: 'SGC · PNN Los Nevados', lensLabel: 'Páramo / cuenca Molinos'),
    (name: 'Cerro Machín · Alto de Toche', barrio: 'Cajamarca / Ibagué, Tolima', url: '$_ovsm/camip-toche/vcm01-2.jpg', videoUrl: null, lat: 4.4920, lon: -75.3890, kind: 'cielo', source: 'SGC OVSM', lensLabel: 'Bosque de palma de cera'),
    (name: 'PNN Los Nevados · Pitayó', barrio: 'Villahermosa, Tolima', url: '$_ovsm/camip-pitayo/vnr06-2.jpg', videoUrl: null, lat: 4.9380, lon: -75.2071, kind: 'cielo', source: 'SGC · PNN Los Nevados', lensLabel: 'Panorámica alta montaña'),
    // Santuario de Flora y Fauna Galeras + Reserva Azufral + Páramos Nariño (SGC OVSP)
    (name: 'SFF Galeras · OVSP Pasto', barrio: 'Santuario Galeras, Pasto, Nariño', url: '$_ovspa/galeras-ovsp000.jpg', videoUrl: null, lat: 1.2104, lon: -77.2570, kind: 'cielo', source: 'SGC · SFF Galeras', lensLabel: 'Santuario Flora y Fauna'),
    (name: 'SFF Galeras · Cerro Morasurco', barrio: 'Buesaco / Pasto, Nariño', url: '$_ovspa/morasurco1001M.jpg', videoUrl: null, lat: 1.2878, lon: -77.2152, kind: 'cielo', source: 'SGC · SFF Galeras', lensLabel: 'Panorámica norte Pasto'),
    (name: 'SFF Galeras · Bruma', barrio: 'Santuario Galeras, Pasto, Nariño', url: '$_ovspa/galeras-bruma000.jpg', videoUrl: null, lat: 1.2240, lon: -77.3390, kind: 'cielo', source: 'SGC · SFF Galeras', lensLabel: 'Bosque de niebla'),
    (name: 'SFF Galeras · Consacá', barrio: 'Consacá, Nariño', url: '$_ovspa/galeras-consaca.jpg', videoUrl: null, lat: 1.2040, lon: -77.4620, kind: 'cielo', source: 'SGC · SFF Galeras', lensLabel: 'Flanco occidental'),
    (name: 'SFF Galeras · Cóndor', barrio: 'Santuario Galeras, Pasto, Nariño', url: '$_ovspa/galeras_condor000.jpg', videoUrl: null, lat: 1.2180, lon: -77.3580, kind: 'cielo', source: 'SGC · SFF Galeras', lensLabel: 'Cráter / páramo'),
    (name: 'Reserva Azufral · Laguna Verde HD', barrio: 'Túquerres, Nariño', url: '$_ovspa/azufral-lag-hd000.jpg', videoUrl: null, lat: 1.0850, lon: -77.7190, kind: 'cielo', source: 'SGC · Reserva Azufral', lensLabel: 'Laguna volcánica HD'),
    (name: 'Reserva Azufral · Lobo', barrio: 'Túquerres, Nariño', url: '$_ovspa/azufral-lobo000.jpg', videoUrl: null, lat: 1.0920, lon: -77.7050, kind: 'cielo', source: 'SGC · Reserva Azufral', lensLabel: 'Páramo Azufral'),
    (name: 'Páramo Chiles · Boliche', barrio: 'Cumbal, Nariño', url: '$_ovspa/chiles-boliche000.jpg', videoUrl: null, lat: 0.8210, lon: -77.9350, kind: 'cielo', source: 'SGC OVSP', lensLabel: 'Páramo frontera sur'),
    (name: 'Páramo Chiles · Canguil', barrio: 'Cumbal, Nariño', url: '$_ovspa/chiles-canguil000.jpg', videoUrl: null, lat: 0.8150, lon: -77.9210, kind: 'cielo', source: 'SGC OVSP', lensLabel: 'Páramo andino'),
    (name: 'Volcán Cumbal · Cumbre', barrio: 'Cumbal, Nariño', url: '$_ovspa/cumbal000.jpg', videoUrl: null, lat: 0.9550, lon: -77.8830, kind: 'cielo', source: 'SGC OVSP', lensLabel: 'Alta montaña Nariño'),
    (name: 'PNN Doña Juana · Páramo', barrio: 'PNN Doña Juana, Nariño', url: '$_ovspa/juana-paramo000.jpg', videoUrl: null, lat: 1.4710, lon: -76.9350, kind: 'cielo', source: 'SGC · PNN Doña Juana', lensLabel: 'Parque Nacional páramo'),
    // PNN Nevado del Huila y PNN Puracé (SGC Popayán)
    (name: 'PNN Nevado del Huila · La Palma', barrio: 'Páez (Belalcázar), Cauca', url: '$_pop/Palma/imagen_web.jpg', videoUrl: null, lat: 2.6237, lon: -75.9587, kind: 'cielo', source: 'SGC · PNN Huila', lensLabel: 'Parque Nacional Huila'),
    (name: 'PNN Nevado del Huila · Caloto', barrio: 'Páez / Toribío, Cauca', url: '$_pop/Caloto/imagen_web.jpg', videoUrl: null, lat: 2.9520, lon: -76.0650, kind: 'cielo', source: 'SGC · PNN Huila', lensLabel: 'Alta montaña Cauca'),
    (name: 'PNN Nevado del Huila · Maravillas', barrio: 'Íquira / Teruel, Huila', url: '$_pop/Maravillas/imagen_web.jpg', videoUrl: null, lat: 2.8940, lon: -75.9480, kind: 'cielo', source: 'SGC · PNN Huila', lensLabel: 'Flanco Huila'),
    (name: 'PNN Nevado del Huila · Tafxnu', barrio: 'Páez, Cauca', url: '$_pop/Tafxnu/imagen_web.jpg', videoUrl: null, lat: 2.9180, lon: -76.0340, kind: 'cielo', source: 'SGC · PNN Huila', lensLabel: 'Páramo Nevado del Huila'),
    (name: 'PNN Puracé · Curiquinga', barrio: 'PNN Puracé, Cauca', url: '$_pop/Curiquinga/imagen_web.jpg', videoUrl: null, lat: 2.3140, lon: -76.3950, kind: 'cielo', source: 'SGC · PNN Puracé', lensLabel: 'Parque Nacional Puracé'),
    (name: 'PNN Puracé · Mina 2', barrio: 'PNN Puracé, Cauca', url: '$_pop/Mina2/imagen_web.jpg', videoUrl: null, lat: 2.3260, lon: -76.4040, kind: 'cielo', source: 'SGC · PNN Puracé', lensLabel: 'Páramo Puracé'),
    (name: 'PNN Puracé · Piocollo', barrio: 'PNN Puracé, Cauca', url: '$_pop/Piocollo/imagen_web.jpg', videoUrl: null, lat: 2.3180, lon: -76.3880, kind: 'cielo', source: 'SGC · PNN Puracé', lensLabel: 'Reserva Puracé Coconucos'),
    (name: 'PNN Puracé · Cerro Sombrero', barrio: 'PNN Puracé, Cauca', url: '$_pop/Sombrero/imagen_web.jpg', videoUrl: null, lat: 2.3110, lon: -76.4010, kind: 'cielo', source: 'SGC · PNN Puracé', lensLabel: 'Páramo Coconucos'),
    (name: 'PNN Puracé · El Púlpito', barrio: 'PNN Puracé, Cauca', url: '$_pop/ElPulpito/imagen_web.jpg', videoUrl: null, lat: 2.3220, lon: -76.3910, kind: 'cielo', source: 'SGC · PNN Puracé', lensLabel: 'Alta montaña Puracé'),
    (name: 'PNN Puracé · Termográfica Mina IR', barrio: 'PNN Puracé, Cauca', url: '$_pop/Mina2_IR/imagen_web.jpg', videoUrl: null, lat: 2.3265, lon: -76.4035, kind: 'cielo', source: 'SGC · PNN Puracé', lensLabel: 'Térmica infrarroja Puracé'),
    (name: 'PNN Puracé · Termográfica Púlpito IR', barrio: 'PNN Puracé, Cauca', url: '$_pop/ElPulpito_IR/imagen_web.jpg', videoUrl: null, lat: 2.3225, lon: -76.3905, kind: 'cielo', source: 'SGC · PNN Puracé', lensLabel: 'Térmica infrarroja Puracé'),
    (name: 'PNN Puracé · Cristales', barrio: 'Puracé / Popayán, Cauca', url: '$_pop/Cristales/imagen_web.jpg', videoUrl: null, lat: 2.3380, lon: -76.4320, kind: 'cielo', source: 'SGC · PNN Puracé', lensLabel: 'Panorámica Puracé'),
    (name: 'Volcán Sotará · Cerro Crespo', barrio: 'Sotará, Cauca', url: '$_pop/CerroCres/imagen_web.jpg', videoUrl: null, lat: 2.1120, lon: -76.5910, kind: 'cielo', source: 'SGC Popayán', lensLabel: 'Bosque andino Sotará'),
    (name: 'Volcán Sotará · Majuas', barrio: 'Sotará, Cauca', url: '$_pop/MajuasSotara/imagen_web.jpg', videoUrl: null, lat: 2.1070, lon: -76.5940, kind: 'cielo', source: 'SGC Popayán', lensLabel: 'Páramo Sotará'),
    (name: 'Macizo Colombiano · Sucubún', barrio: 'San Sebastián, Cauca', url: '$_pop/MajuasSucubun/imagen_web.jpg', videoUrl: null, lat: 2.0250, lon: -76.5820, kind: 'cielo', source: 'SGC Popayán', lensLabel: 'Macizo Colombiano'),
  ];

  /// Devuelve todo el catálogo nacional ordenado por distancia a ([lat], [lon]).
  static List<Map<String, dynamic>> all(double lat, double lon, {int limit = 80}) =>
      _query(lat, lon, limit: limit, maxKm: null);

  /// Devuelve hasta [limit] cámaras colombianas verificadas cercanas a ([lat], [lon]).
  static List<Map<String, dynamic>> discoverNear(
    double lat,
    double lon, {
    int limit = 50,
  }) =>
      _query(lat, lon, limit: limit, maxKm: 320);

  static List<Map<String, dynamic>> _query(
    double lat,
    double lon, {
    required int limit,
    required double? maxKm,
  }) {
    final ranked = _catalog
        .map((c) => (cam: c, dist: RainEtaCalculator.haversineKm(lat, lon, c.lat, c.lon)))
        .where((x) => maxKm == null || x.dist <= maxKm)
        .toList()
      ..sort((a, b) => a.dist.compareTo(b.dist));
    return [
      for (final item in ranked.take(limit))
        {
          'name': item.cam.name,
          'barrio': item.cam.barrio,
          'lat': item.cam.lat,
          'lon': item.cam.lon,
          'url': item.cam.url,
          if (item.cam.videoUrl != null) 'videoUrl': item.cam.videoUrl,
          'kind': item.cam.kind,
          'source': item.cam.source,
          'lensLabel': item.cam.lensLabel,
          'bearingCardinal': RainEtaCalculator.bearingCardinal(lat, lon, item.cam.lat, item.cam.lon),
          'distanceKm': double.parse(item.dist.toStringAsFixed(1)),
          'ageMinutes': null,
        },
    ];
  }
}
