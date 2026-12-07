import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/core/widgets/navigation/nano_living_pose_catalog.dart';
import 'package:nanoai/core/widgets/navigation/nano_owl_living_controller.dart';

void main() {
  group('NanoOwlLivingController — prioridades y emociones', () {
    test('gestos verticales activan enojado (arriba) y feliz (abajo), laterales mantienen seguimiento normal', () {
      final ctrl = NanoOwlLivingController();
      addTearDown(ctrl.dispose);
      final owner = Object();

      ctrl.reportGestureMotion(owner, const Offset(0.0, -0.6));
      expect(ctrl.state.emotion, NanoOwlEmotion.enojado);
      expect(ctrl.state.source, NanoOwlSignalSource.gesture);

      ctrl.reportGestureMotion(owner, const Offset(0.0, 0.6));
      expect(ctrl.state.emotion, NanoOwlEmotion.feliz);

      ctrl.reportGestureMotion(owner, const Offset(0.8, 0.05));
      expect(ctrl.state.emotion, NanoOwlEmotion.normal);

      ctrl.endGestureMotion(owner, landed: true);
    });

    test('secuencia de toques escala feliz -> enamorado -> enamoradoNivel2', () {
      final ctrl = NanoOwlLivingController();
      addTearDown(ctrl.dispose);

      ctrl.reportTapPress();
      expect(ctrl.state.emotion, NanoOwlEmotion.feliz);

      ctrl.reportTapPress();
      expect(ctrl.state.emotion, NanoOwlEmotion.enamorado);

      ctrl.reportTapPress();
      expect(ctrl.state.emotion, NanoOwlEmotion.enamoradoNivel2);
    });

    test('scroll de página no interrumpe gestos ni reacciones de mayor prioridad', () {
      final ctrl = NanoOwlLivingController();
      addTearDown(ctrl.dispose);
      final owner = Object();

      ctrl.reportGestureMotion(owner, const Offset(0.0, -0.7));
      ctrl.reportScrollDelta(40, 0);
      expect(ctrl.state.source, NanoOwlSignalSource.gesture);
      expect(ctrl.state.emotion, NanoOwlEmotion.enojado);

      ctrl.endGestureMotion(owner);
      ctrl.reportTapPress();
      ctrl.reportScrollDelta(40, 0);
      expect(ctrl.state.source, NanoOwlSignalSource.reaction);
      expect(ctrl.state.emotion, NanoOwlEmotion.feliz);
    });

    test('contexto activa sorprendido al escuchar voz y pensando al procesar o buscar', () {
      final ctrl = NanoOwlLivingController();
      addTearDown(ctrl.dispose);

      ctrl.syncAppContext(isListening: true, isProcessing: false, searchExpanded: false);
      expect(ctrl.state.emotion, NanoOwlEmotion.sorprendido);

      ctrl.syncAppContext(isListening: false, isProcessing: true, searchExpanded: false);
      expect(ctrl.state.emotion, NanoOwlEmotion.pensando);

      ctrl.syncAppContext(isListening: false, isProcessing: false, searchExpanded: true);
      expect(ctrl.state.emotion, NanoOwlEmotion.pensando);

      ctrl.syncAppContext(isListening: false, isProcessing: false, searchExpanded: false);
      expect(ctrl.state.emotion, NanoOwlEmotion.normal);
    });

    test('dormido solo entra en reposo libre y despierta limpio', () {
      final ctrl = NanoOwlLivingController();
      addTearDown(ctrl.dispose);

      ctrl.syncAppContext(isListening: true, isProcessing: false, searchExpanded: false);
      ctrl.enterSleep();
      expect(ctrl.state.emotion, NanoOwlEmotion.sorprendido);

      ctrl.syncAppContext(isListening: false, isProcessing: false, searchExpanded: false);
      ctrl.enterSleep();
      expect(ctrl.state.emotion, NanoOwlEmotion.dormido);

      ctrl.wakeFromSleep();
      expect(ctrl.state.emotion, NanoOwlEmotion.normal);
    });
  });

  group('NanoLivingPoseCatalog & histéresis ocular', () {
    test('contiene 8 packs × 12 poses = 96 poses únicas y 12 fases dormido', () {
      expect(NanoLivingPoseCatalog.allPoses.length, 96);
      expect(NanoLivingPoseCatalog.allPoses.toSet().length, 96);

      final sleepPoses = {
        for (var i = 0; i < 12; i++)
          NanoLivingPoseCatalog.resolvePose(
            look: Offset.zero,
            active: false,
            pressed: false,
            emotion: NanoOwlEmotion.dormido,
            sleepPhase: i,
          ),
      };
      expect(sleepPoses.length, 12);
    });

    test('parpadeo paralelo cierra los ojos en los 12 ángulos usando dormidoPack[slot] o párpado nativo', () {
      for (final emotion in NanoOwlEmotion.values) {
        if (emotion == NanoOwlEmotion.dormido) continue;
        final baseFrontal = NanoLivingPoseCatalog.resolvePose(
          look: Offset.zero,
          active: false,
          pressed: false,
          emotion: emotion,
        );
        final blinkedFrontal = NanoLivingPoseCatalog.blinkPose(
          0.9,
          basePose: baseFrontal,
          emotion: emotion,
        );
        expect(blinkedFrontal, isNot(baseFrontal));

        // Giro 3/4 izquierda (slot 2) parpadea exactamente con dormidoPack[2].
        final baseLeftTurn = NanoLivingPoseCatalog.resolvePose(
          look: const Offset(-0.85, 0.0),
          active: false,
          pressed: false,
          emotion: emotion,
        );
        final blinkedLeftTurn = NanoLivingPoseCatalog.blinkPose(
          0.9,
          basePose: baseLeftTurn,
          emotion: emotion,
        );
        expect(blinkedLeftTurn, NanoLivingPoseCatalog.dormidoPack[2]);
      }
    });

    test('histéresis angular y radial evita rebotes en fronteras de octante', () {
      // Cerca de 25° (justo pasada la frontera de 22.5°): conserva right si venía de right.
      final dir = NanoOwlDirection.fromOffset(
        const Offset(0.906, 0.422),
        previous: NanoOwlDirection.right,
      );
      expect(dir, NanoOwlDirection.right);

      // Radio 0.18 (< deadzone 0.22 pero > 0.22 * 0.72): conserva dirección previa.
      final held = NanoOwlDirection.fromOffset(
        const Offset(0.18, 0.0),
        previous: NanoOwlDirection.right,
      );
      expect(held, NanoOwlDirection.right);
    });
  });
}
