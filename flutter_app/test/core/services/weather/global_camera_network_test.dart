// global_camera_network_test.dart — Pruebas de ruteo y parseo de cámaras mundiales.
//
// QUÉ HACE: Verifica los catálogos estáticos (HKO y observatorios NOAA GML) y el parseo de
// DriveBC e Islandia Vegagerðin usando `MockClient` sin tráfico externo ni mocks de lógica.
// CÓMO FUNCIONA: Alimenta respuestas JSON reales en forma de esquema verificado contra APIs
// en vivo (`HTTP 200`) y valida coordenadas, filtrado `marked_stale` y URLs HTTPS directas.
// POR QUÉ EXISTE: Protege las nuevas integraciones globales contra regresiones de esquema.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nanoai/core/services/weather/global_camera_extra_fetchers.dart';
import 'package:nanoai/core/services/weather/global_camera_network.dart';
import 'package:nanoai/core/services/weather/hong_kong_camera_network.dart';

void main() {
  test('HongKongCameraNetwork expone 10 camaras HTTPS oficiales', () {
    final cams = HongKongCameraNetwork.all();
    expect(cams.length, 10);
    for (final c in cams) {
      expect('${c['url']}', startsWith('https://www.hko.gov.hk/'));
      expect(c['lat'], inInclusiveRange(22.0, 22.7));
      expect(c['lon'], inInclusiveRange(113.7, 114.6));
    }
  });

  test('GlobalCameraNetwork descubre NOAA GML en Hawai y Polo Sur', () async {
    final hawaii = await GlobalCameraNetwork.discoverNear(19.55, -155.55);
    expect(hawaii, isNotEmpty);
    expect(hawaii.first['name'], contains('Mauna Loa'));
    expect(hawaii.first['url'], startsWith('https://gml.noaa.gov/'));

    final pole = await GlobalCameraNetwork.discoverNear(-89.9, 0.0);
    expect(pole, isNotEmpty);
    expect(pole.first['name'], contains('South Pole'));
  });

  test('fetchDriveBc filtra camaras stale y resuelve URL absoluta HTTPS', () async {
    final mock = MockClient((_) async => http.Response(
          jsonEncode([
            {
              'name': 'Creston - W',
              'is_on': true,
              'should_appear': true,
              'marked_stale': false,
              'links': {'imageDisplay': '/images/1152.jpg?t=1'},
              'location': {
                'coordinates': [-116.52, 49.11]
              },
            },
            {
              'name': 'Stale Cam',
              'is_on': true,
              'should_appear': true,
              'marked_stale': true,
              'links': {'imageDisplay': '/images/999.jpg'},
              'location': {
                'coordinates': [-120.0, 50.0]
              },
            },
          ]),
          200,
        ));
    final cams = await GlobalCameraExtraFetchers.fetchDriveBc(mock);
    expect(cams.length, 1);
    expect(cams.first.url, 'https://www.drivebc.ca/images/1152.jpg?t=1');
    expect(cams.first.lat, closeTo(49.11, 1e-4));
  });

  test('fetchIceland parsea Breidd/Lengd/Slod de Vegagerdin', () async {
    final mock = MockClient((_) async => http.Response(
          jsonEncode([
            {
              'Myndavel': 'Hellisheiði',
              'Skyring': 'Hellisheiði séð til vesturs',
              'Slod': 'https://www.vegagerdin.is/vgdata/vefmyndavelar/hellisheidi_1.jpg',
              'Breidd': 64.018296,
              'Lengd': -21.342636,
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ));
    final cams = await GlobalCameraExtraFetchers.fetchIceland(mock);
    expect(cams.length, 1);
    expect(cams.first.lat, closeTo(64.0183, 1e-4));
    expect(cams.first.url, startsWith('https://www.vegagerdin.is/'));
  });
}
