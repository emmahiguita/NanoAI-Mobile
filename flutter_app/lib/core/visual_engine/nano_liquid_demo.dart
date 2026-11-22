import 'package:flutter/material.dart';

import '../widgets/navigation/nano_living_pose_catalog.dart';
import 'nano_liquid_motion.dart';

/// Laboratorio interactivo del motor `Nano Liquid Motion Engine` con las poses WebP reales.
///
/// QUÉ HACE:
/// - Permite auditar en vivo el tamaño de inspección (`140 dp`) y el tamaño real de la
///   barra inferior (`46 dp`) con las 8 emociones reales, rebote elástico, plasma GLSL
///   y partículas de desintegración.
class NanoLiquidDemo extends StatefulWidget {
  const NanoLiquidDemo({super.key});

  @override
  State<NanoLiquidDemo> createState() => _NanoLiquidDemoState();
}

class _NanoLiquidDemoState extends State<NanoLiquidDemo> {
  static const _emotions = [
    (NanoOwlEmotion.normal, 'Normal'),
    (NanoOwlEmotion.feliz, 'Feliz'),
    (NanoOwlEmotion.enojado, 'Enojado'),
    (NanoOwlEmotion.sorprendido, 'Sorprendido'),
    (NanoOwlEmotion.enamorado, 'Enamorado'),
    (NanoOwlEmotion.dormido, 'Dormido'),
    (NanoOwlEmotion.pensando, 'Pensando'),
  ];

  final _bigKey = GlobalKey<NanoLiquidMotionState>();
  final _dockKey = GlobalKey<NanoLiquidMotionState>();

  NanoOwlEmotion _emotion = NanoOwlEmotion.normal;
  bool _plasma = true;
  String _lastGesture = 'Toca o desliza el búho';

  void _setEmotion(NanoOwlEmotion next, String label, {bool dissolve = false}) {
    setState(() {
      _emotion = next;
      _lastGesture = label;
    });
    _bigKey.currentState?.react(bounce: 0.9, dissolve: dissolve);
    _dockKey.currentState?.react(bounce: 0.75, dissolve: dissolve);
  }

  @override
  Widget build(BuildContext context) {
    final poseAsset = NanoLivingPoseCatalog.resolvePose(
      look: Offset.zero,
      active: false,
      pressed: false,
      emotion: _emotion,
    );
    const featherAsset = NanoLivingPoseCatalog.featherBodyTexture;

    return Scaffold(
      backgroundColor: const Color(0xFF0B1018),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('Nano Liquid Motion Engine'),
        actions: [
          IconButton(
            tooltip: 'Plasma GLSL',
            onPressed: () => setState(() => _plasma = !_plasma),
            icon: Icon(_plasma ? Icons.auto_awesome : Icons.auto_awesome_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Text(
                _lastGesture,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              NanoLiquidMotion(
                key: _bigKey,
                poseAsset: poseAsset,
                featherAsset: featherAsset,
                size: 148,
                plasma: _plasma,
                onTap: () => _setEmotion(
                  NanoOwlEmotion.sorprendido,
                  'Tap · Elastic Bounce + Dissolve',
                  dissolve: true,
                ),
                onSwipeUp: () => _setEmotion(
                  NanoOwlEmotion.enojado,
                  'Swipe arriba · Enojado',
                ),
                onSwipeDown: () => _setEmotion(
                  NanoOwlEmotion.feliz,
                  'Swipe abajo · Feliz',
                ),
                onSwipeLeft: () => _setEmotion(
                  NanoOwlEmotion.pensando,
                  'Swipe izquierda · Pensando',
                ),
                onSwipeRight: () => _setEmotion(
                  NanoOwlEmotion.enamorado,
                  'Swipe derecha · Enamorado',
                ),
              ),
              const SizedBox(height: 28),
              Container(
                height: 58,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(Icons.home_rounded, color: Colors.white.withValues(alpha: 0.85)),
                    Icon(Icons.public_rounded, color: Colors.white.withValues(alpha: 0.65)),
                    Icon(Icons.terminal_rounded, color: Colors.white.withValues(alpha: 0.65)),
                    NanoLiquidMotion(
                      key: _dockKey,
                      poseAsset: poseAsset,
                      featherAsset: featherAsset,
                      size: 46,
                      plasma: _plasma,
                      onTap: () => _dockKey.currentState?.react(
                        bounce: 0.9,
                        dissolve: true,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final (emo, label) in _emotions)
                    ChoiceChip(
                      label: Text(label),
                      selected: _emotion == emo,
                      onSelected: (_) => _setEmotion(emo, 'Emoción · $label'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () {
                      _bigKey.currentState?.react(bounce: 1.0);
                      _dockKey.currentState?.react(bounce: 1.0);
                    },
                    icon: const Icon(Icons.bolt_rounded),
                    label: const Text('Bounce'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      _bigKey.currentState?.react(bounce: 0.7, dissolve: true);
                      _dockKey.currentState?.react(bounce: 0.7, dissolve: true);
                    },
                    icon: const Icon(Icons.blur_on_rounded),
                    label: const Text('Dissolve'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
