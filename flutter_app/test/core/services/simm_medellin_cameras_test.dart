import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nanoai/core/services/weather/simm_medellin_cameras.dart';

void main() {
  test('usa link_foto minúscula y descarta el placeholder imagen.jpg', () async {
    String? outFields;
    final client = MockClient((request) async {
      outFields = request.url.queryParameters['outFields'];
      return http.Response(
        jsonEncode({
          'type': 'FeatureCollection',
          'features': [
            {
              'type': 'Feature',
              'geometry': {'type': 'Point', 'coordinates': [-75.6, 6.25]},
              'properties': {
                'direccion': 'Cr 1',
                'localizacion': 'Centro',
                'link_foto': 'https://www.medellin.gov.co/simm/camaras-cctv/imagen78.jpg',
              },
            },
            {
              'type': 'Feature',
              'geometry': {'type': 'Point', 'coordinates': [-75.61, 6.26]},
              'properties': {
                'direccion': 'Cr 2',
                'localizacion': 'Centro',
                'link_foto': 'https://www.medellin.gov.co/simm/camaras-cctv/imagen.jpg',
              },
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final cams = await SimmMedellinCameras.toWebCameras(
      client,
      6.25,
      -75.6,
      forceRefresh: true,
    );

    expect(outFields, contains('link_foto'));
    expect(cams, hasLength(1));
    expect(cams.first['name'], 'Centro');
    expect(cams.first['url'], contains('imagen78.jpg'));
    expect(cams.first['source'], 'SIMM Medellín');
  });
}
