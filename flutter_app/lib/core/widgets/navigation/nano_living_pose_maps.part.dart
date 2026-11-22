part of 'nano_living_pose_catalog.dart';

/// Mapeo paralelo 1:1 de las 12 poses (0..11) compartido por todos los packs.
/// Cada emoción conserva la misma cuadrícula direccional (0..9), su propio
/// parpadeo/pulso (10, y 11 en normal) y su clímax al presionar (11, o 5 en normal).
class _EmotionPoseMap {
  const _EmotionPoseMap({
    required this.pack,
    this.blinkMid = 10,
    this.blinkClosed = 10,
    this.climax = 11,
  });

  final List<String> pack;
  final int blinkMid, blinkClosed, climax;

  int get center => 0;
  int get left => 1;
  int get upLeft => 2;
  int get turnLeft => 2;
  int get upRight => 3;
  int get up => 4;
  int get active => 5;
  int get right => 6;
  int get turnRight => 6;
  int get downRight => 7;
  int get down => 8;
  int get downLeft => 9;

  String at(int i) => pack[i];
}

/// Resuelve el pack paralelo 12/12 correspondiente a cada emoción del atlas.
_EmotionPoseMap _owlPoseMap(NanoOwlEmotion emotion) => switch (emotion) {
  NanoOwlEmotion.normal => const _EmotionPoseMap(
    pack: NanoLivingPoseCatalog.normalPack,
    blinkMid: 10,
    blinkClosed: 11,
    climax: 5,
  ),
  NanoOwlEmotion.feliz => const _EmotionPoseMap(
    pack: NanoLivingPoseCatalog.felizPack,
  ),
  NanoOwlEmotion.enojado => const _EmotionPoseMap(
    pack: NanoLivingPoseCatalog.enojadoPack,
  ),
  NanoOwlEmotion.sorprendido => const _EmotionPoseMap(
    pack: NanoLivingPoseCatalog.sorprendidoPack,
  ),
  NanoOwlEmotion.enamorado => const _EmotionPoseMap(
    pack: NanoLivingPoseCatalog.enamoradoPack,
  ),
  NanoOwlEmotion.enamoradoNivel2 => const _EmotionPoseMap(
    pack: NanoLivingPoseCatalog.enamoradoNv2Pack,
  ),
  NanoOwlEmotion.dormido => const _EmotionPoseMap(
    pack: NanoLivingPoseCatalog.dormidoPack,
  ),
  NanoOwlEmotion.pensando => const _EmotionPoseMap(
    pack: NanoLivingPoseCatalog.pensandoPack,
    blinkMid: 11,
    blinkClosed: 11,
    climax: 10,
  ),
};
