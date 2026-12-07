import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/services/weather/colombia_camera_network.dart';
import 'package:nanoai/core/services/weather/geonet_camera_network.dart';
import 'package:nanoai/core/services/weather/igepn_camera_network.dart';
import 'package:nanoai/core/services/weather/medellin_fixed_cameras.dart';

void main() {
  test('catálogo nacional incluye SGC y el video de Bogotá', () {
    final all = ColombiaCameraNetwork.all(6.24, -75.58);
    expect(all.length, greaterThanOrEqualTo(36));
    expect(all.any((c) => c['videoUrl'] != null), isTrue);
  });

  test('discoverNear excluye cámaras sin imagen', () {
    final near = ColombiaCameraNetwork.discoverNear(6.24, -75.58);
    expect(near, isNotEmpty);
    expect(near.every((c) => '${c['url']}'.isNotEmpty), isTrue);
  });

  test('redes internacionales y fijas de Medellín', () {
    expect(GeoNetCameraNetwork.all(), hasLength(11));
    expect(IgEpnCameraNetwork.all(), hasLength(10));
    expect(MedellinFixedCameras.toWebCameras(), hasLength(2));
  });
}
