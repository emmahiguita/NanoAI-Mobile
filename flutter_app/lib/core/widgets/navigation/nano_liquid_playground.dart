import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'nano_living_pose_catalog.dart';
import 'nano_navigation_owl_face.dart';
import 'nano_owl_living_controller.dart';
import 'nano_plasma_demo.dart';

/// Selector de ánimo vivo y Playground de auditoría en tiempo real para Nano:
/// permite elegir el ánimo real del búho en la barra (o Automático) e inspeccionar
/// las 8 emociones, las 8 direcciones y el render real de la barra.
class NanoLiquidPlayground extends ConsumerStatefulWidget {
  const NanoLiquidPlayground({super.key});

  /// Abre el selector de ánimo / Playground como hoja modal sin alterar rutas.
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NanoLiquidPlayground(),
    );
  }

  @override
  ConsumerState<NanoLiquidPlayground> createState() =>
      _NanoLiquidPlaygroundState();
}

class _NanoLiquidPlaygroundState extends ConsumerState<NanoLiquidPlayground> {
  static const List<(NanoOwlEmotion?, String)> _moods = [
    (null, 'Auto'),
    (NanoOwlEmotion.normal, 'Normal'),
    (NanoOwlEmotion.feliz, 'Feliz'),
    (NanoOwlEmotion.enojado, 'Enojado'),
    (NanoOwlEmotion.sorprendido, 'Sorprendido'),
    (NanoOwlEmotion.enamorado, 'Enamorado'),
    (NanoOwlEmotion.enamoradoNivel2, 'Amor Nv2'),
    (NanoOwlEmotion.dormido, 'Dormido'),
    (NanoOwlEmotion.pensando, 'Pensando'),
  ];

  Offset _gaze = Offset.zero;
  bool _active = false;
  bool _pressed = false;
  bool _dark = true;

  void _updateGaze(Offset local, double boxSize) {
    final half = boxSize / 2;
    setState(() {
      _gaze = Offset(
        ((local.dx - half) / half).clamp(-1.0, 1.0),
        ((local.dy - half) / half).clamp(-1.0, 1.0),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final bg = _dark ? const Color(0xFF0E131B) : const Color(0xFFF3F5FA);
    final fg = _dark ? Colors.white : const Color(0xFF151922);
    final brightness = _dark ? Brightness.dark : Brightness.light;
    final snap = ref.watch(nanoOwlLivingProvider);
    final living = ref.read(nanoOwlLivingProvider.notifier);
    final pinned = living.userMood;
    final previewEmotion = pinned ?? snap.emotion;
    final dirLabel = NanoOwlDirection.fromOffset(_gaze).label;
    final resolved = NanoLivingPoseCatalog.resolvePose(
      look: _gaze,
      active: _active,
      pressed: _pressed,
      emotion: previewEmotion,
    );
    final poseName = NanoLivingPoseCatalog.shortPoseName(resolved);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: fg.withValues(alpha: 0.12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text('Nano Living Audit',
                  style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w600)),
              const Spacer(),
              IconButton(
                tooltip: 'Nano Plasma Lab (12 poses)',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const NanoPlasmaDemo()),
                ),
                icon: Icon(Icons.auto_awesome, color: fg),
              ),
              IconButton(
                onPressed: () => setState(() => _dark = !_dark),
                icon: Icon(_dark ? Icons.light_mode : Icons.dark_mode, color: fg),
              ),
            ],
          ),
          Text('$dirLabel · $poseName',
              style: TextStyle(color: fg.withValues(alpha: 0.72), fontSize: 11)),
          const SizedBox(height: 12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanDown: (d) => _updateGaze(d.localPosition, 172),
            onPanUpdate: (d) => _updateGaze(d.localPosition, 172),
            onPanEnd: (_) => setState(() => _gaze = Offset.zero),
            child: SizedBox.square(
              dimension: 172,
              child: Center(
                child: NanoNavigationOwlFace(
                  size: 132,
                  brightness: brightness,
                  active: _active,
                  pressed: _pressed,
                  lookOffset: _gaze,
                  emotionOverride: previewEmotion,
                  standalone: true,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: (_dark ? Colors.white : Colors.black).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: fg.withValues(alpha: 0.10), width: 0.5),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(Icons.home_rounded, color: fg.withValues(alpha: 0.85), size: 20),
                Icon(Icons.view_in_ar_outlined, color: fg.withValues(alpha: 0.6), size: 20),
                Icon(Icons.terminal_rounded, color: fg.withValues(alpha: 0.6), size: 20),
                NanoNavigationOwlFace(
                  size: 46,
                  brightness: brightness,
                  active: _active,
                  pressed: _pressed,
                  lookOffset: _gaze,
                  emotionOverride: previewEmotion,
                  standalone: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _moods.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final (emo, label) = _moods[i];
                return ChoiceChip(
                  label: Text(label, style: const TextStyle(fontSize: 11)),
                  selected: pinned == emo,
                  onSelected: (_) {
                    living.setUserMood(emo);
                    setState(() {});
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: [
              FilterChip(
                label: const Text('Morph Activo'),
                selected: _active,
                onSelected: (v) => setState(() => _active = v),
              ),
              FilterChip(
                label: const Text('Presionado'),
                selected: _pressed,
                onSelected: (v) => setState(() => _pressed = v),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
