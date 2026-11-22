import 'package:flutter/material.dart';

import 'nano_living_pose_catalog.dart';
import 'nano_plasma_owl.dart';

/// Laboratorio interactivo de `Nano Plasma Motion Engine` con las 12 poses WebP reales.
///
/// QUÉ HACE:
/// - Permite auditar en vivo el tamaño de inspección (`190 dp`) y el tamaño real
///   del FAB (`46 dp`), probando Rebote, Goma, Partículas y cada una de las 12 poses
///   originales de `NanoLivingPoseCatalog.normalPack`.
class NanoPlasmaDemo extends StatefulWidget {
  const NanoPlasmaDemo({super.key});

  @override
  State<NanoPlasmaDemo> createState() => _NanoPlasmaDemoState();
}

class _NanoPlasmaDemoState extends State<NanoPlasmaDemo> {
  final _owlKey = GlobalKey<NanoPlasmaOwlState>();
  final _fabKey = GlobalKey<NanoPlasmaOwlState>();
  int _selectedPose = 0;

  static const _labels = [
    'Frontal',
    'Atento',
    'Izquierda',
    'Derecha',
    'Arriba',
    'Lateral',
    'Arriba derecha',
    'Arriba izquierda',
    'Abajo',
    'Abajo derecha',
    'Entrecerrado',
    'Dormido',
  ];

  void _activateEffect(Offset direction, {bool disintegrate = false}) {
    _owlKey.currentState?.react(
      direction: direction,
      intensity: 0.85,
      disintegrate: disintegrate,
    );
    _fabKey.currentState?.react(
      direction: direction,
      intensity: 0.75,
      disintegrate: disintegrate,
    );
  }

  @override
  Widget build(BuildContext context) {
    const poses = NanoLivingPoseCatalog.normalPack;
    const feather = NanoLivingPoseCatalog.featherBodyTexture;

    return Scaffold(
      backgroundColor: const Color(0xFF10131D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF10131D),
        foregroundColor: Colors.white,
        title: const Text('Nano Motion Lab'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text(
                'Plasma · Goma · Rebote · Partículas',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 28),
              Center(
                child: NanoPlasmaOwl(
                  key: _owlKey,
                  size: 190,
                  poseAsset: poses[_selectedPose],
                  featherAsset: feather,
                  onSwipe: (_) => _fabKey.currentState?.react(intensity: 0.65),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _labels[_selectedPose],
                style: const TextStyle(color: Colors.white, fontSize: 20),
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: () => _activateEffect(const Offset(0, -1)),
                    child: const Text('Rebote'),
                  ),
                  FilledButton(
                    onPressed: () => _activateEffect(const Offset(1, 0)),
                    child: const Text('Goma'),
                  ),
                  FilledButton(
                    onPressed: () => _activateEffect(
                      const Offset(0, 1),
                      disintegrate: true,
                    ),
                    child: const Text('Partículas'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'Seleccionar pose (12 reales)',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 7,
                runSpacing: 7,
                children: List.generate(poses.length, (i) {
                  return ChoiceChip(
                    label: Text('${i + 1}'),
                    selected: _selectedPose == i,
                    onSelected: (_) {
                      setState(() => _selectedPose = i);
                      _activateEffect(const Offset(0, -1));
                    },
                  );
                }),
              ),
              const SizedBox(height: 28),
              const Text(
                'Prueba final: tamaño real de FAB (46 dp)',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              NanoPlasmaOwl(
                key: _fabKey,
                size: 46,
                poseAsset: poses[_selectedPose],
                featherAsset: feather,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
