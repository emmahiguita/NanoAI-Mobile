import 'package:flutter/material.dart';
import 'nano_owl_living_models.dart';

export 'nano_owl_living_models.dart';

part 'nano_living_pose_packs.part.dart';
part 'nano_living_pose_maps.part.dart';

/// Catálogo SOLID completo con las 96 poses (8 packs × 12 poses) y la textura
/// completa de plumaje blanco para la masa deformable.
/// Usa copias WebP optimizadas (`living_character_webp/`) manteniendo los PNGs
/// originales intactos en disco para reducir ~80 MB en APK y 16× la RAM de decodificación.
abstract final class NanoLivingPoseCatalog {
  static const String featherBodyTexture =
      'assets/nano/living_character_webp/textures/feather_body_texture.webp';

  static const List<String> normalPack = _normalPackAssets;
  static const List<String> felizPack = _felizPackAssets;
  static const List<String> enojadoPack = _enojadoPackAssets;
  static const List<String> sorprendidoPack = _sorprendidoPackAssets;
  static const List<String> enamoradoPack = _enamoradoPackAssets;
  static const List<String> enamoradoNv2Pack = _enamoradoNv2PackAssets;
  static const List<String> dormidoPack = _dormidoPackAssets;
  static const List<String> pensandoPack = _pensandoPackAssets;

  static final List<String> allPoses = [
    ...normalPack,
    ...felizPack,
    ...enojadoPack,
    ...sorprendidoPack,
    ...enamoradoPack,
    ...enamoradoNv2Pack,
    ...dormidoPack,
    ...pensandoPack,
  ];

  static final Set<String> _glintCapablePoses = {
    normalPack[0],
    normalPack[1],
    normalPack[4],
    normalPack[5],
    normalPack[8],
    normalPack[9],
    felizPack[0],
    felizPack[1],
    felizPack[4],
    felizPack[5],
    sorprendidoPack[0],
    sorprendidoPack[1],
    sorprendidoPack[4],
    sorprendidoPack[5],
    sorprendidoPack[9],
  };

  /// Indica si la pose admite reflejo especular frontal sin desalinear ojos o corazones.
  static bool supportsEyeGlint(String posePath) =>
      _glintCapablePoses.contains(posePath);

  /// Nombre compacto de la pose activa para inspección en el Playground.
  static String shortPoseName(String posePath) {
    final file = posePath.split('/').last;
    if (file.endsWith('.webp')) return file.substring(0, file.length - 5);
    return file.endsWith('.png') ? file.substring(0, file.length - 4) : file;
  }

  /// Aplica parpadeo paralelo por índice (0..11): en frontal usa el párpado
  /// nativo de la emoción cuando existe, y en cualquier giro/inclinación (1..11)
  /// usa el mismo índice paralelo de `dormidoPack[slot]` para cerrar los ojos
  /// conservando idéntica orientación y posición de cabeza.
  static String blinkPose(
    double blink, {
    required String basePose,
    NanoOwlEmotion emotion = NanoOwlEmotion.normal,
  }) {
    if (emotion == NanoOwlEmotion.dormido || blink <= .18) return basePose;
    final map = _owlPoseMap(emotion);
    final slot = map.pack.indexOf(basePose);
    if (slot < 0) return basePose;
    if (slot == 0) {
      if (emotion == NanoOwlEmotion.normal) {
        return blink > .58 ? normalPack[11] : normalPack[10];
      }
      if (blink <= .58) return basePose;
      return switch (emotion) {
        NanoOwlEmotion.feliz => felizPack[10],
        NanoOwlEmotion.enojado => enojadoPack[10],
        NanoOwlEmotion.pensando => pensandoPack[11],
        _ => dormidoPack[0],
      };
    }
    return blink > .58 ? dormidoPack[slot] : basePose;
  }

  /// Elige la pose de la emoción según el octante (con histéresis opcional) y el giro.
  static String resolvePose({
    required Offset look,
    required bool active,
    required bool pressed,
    NanoOwlEmotion emotion = NanoOwlEmotion.normal,
    int sleepPhase = 0,
    NanoOwlDirection? previousDirection,
  }) {
    if (emotion == NanoOwlEmotion.dormido) {
      return dormidoPack[sleepPhase % dormidoPack.length];
    }
    final map = _owlPoseMap(emotion);
    final dir = NanoOwlDirection.fromOffset(look, previous: previousDirection);
    final strongSide = look.dx.abs() >= 0.58;
    if (strongSide && dir == NanoOwlDirection.left) {
      return map.at(map.turnLeft);
    }
    if (strongSide && dir == NanoOwlDirection.right) {
      return map.at(map.turnRight);
    }
    return switch (dir) {
      NanoOwlDirection.up => map.at(map.up),
      NanoOwlDirection.down => map.at(map.down),
      NanoOwlDirection.left => map.at(map.left),
      NanoOwlDirection.right => map.at(map.right),
      NanoOwlDirection.upLeft => map.at(map.upLeft),
      NanoOwlDirection.upRight => map.at(map.upRight),
      NanoOwlDirection.downLeft => map.at(map.downLeft),
      NanoOwlDirection.downRight => map.at(map.downRight),
      NanoOwlDirection.center => map.at(
        pressed ? map.climax : (active ? map.active : map.center),
      ),
    };
  }
}
