import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../core/progress.dart';
import '../game/vial_geom.dart';
import 'common.dart';

/// The bottle collection: every vessel design, unlocked as you reach its world.
class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key});

  static const _looks = [
    [0, 1, 2, 3],
    [4, 4, 4, 4],
    [6, 7, 5, 2],
    [3, 3, 3, 3],
  ];
  static const _ribbons = [
    (Color(0xFF3FA0FF), Color(0xFF1450B0)),
    (Color(0xFFFF4D7A), Color(0xFFA0123E)),
    (Color(0xFF2EC98A), Color(0xFF0F7A4E)),
    (Color(0xFFFF9B3D), Color(0xFFB0500C)),
  ];

  @override
  Widget build(BuildContext context) {
    final unlockedWorlds = chapterIndexFor(Progress.instance.unlocked) + 1;
    final ch = chapterFor(Progress.instance.unlocked);
    return Scaffold(
      backgroundColor: kNavy,
      body: ShaderBackdrop(
        chapter: ch,
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Row(children: [
                IconTile(icon: Icons.arrow_back_rounded, size: 52, onTap: () => Navigator.of(context).pop()),
                const SizedBox(width: 12),
                const GameText('Bottles', size: 34),
                const Spacer(),
                const LumensChip(),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 6),
              child: Text('Every world brings a new glass design. Collect them all.',
                  textAlign: TextAlign.center, style: label(14.5, color: const Color(0xFFD9CCFF))),
            ),
            Expanded(
              child: GridView.builder(
                padding: EdgeInsets.fromLTRB(14, 8, 14, 30 + MediaQuery.of(context).padding.bottom),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 16, crossAxisSpacing: 12, childAspectRatio: 0.56),
                itemCount: kShapes.length,
                itemBuilder: (_, i) {
                  final world = i + 1; // shape i first appears in world i+1
                  final owned = world <= unlockedWorlds;
                  final rib = _ribbons[i % _ribbons.length];
                  return GoldPanel(
                    radius: 26,
                    padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
                    child: Column(children: [
                      Expanded(
                        child: Stack(alignment: Alignment.bottomCenter, children: [
                          if (owned) const Positioned.fill(child: Center(child: LightRays(size: 200, color: Color(0xFFC9B2FF)))),
                          const Positioned(bottom: 0, child: Pedestal(width: 130, rays: false)),
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 8,
                            bottom: 22,
                            child: VialPreview(shape: kShapes[i], colors: _looks[i], sealed: _looks[i].toSet().length == 1, locked: !owned),
                          ),
                          if (owned) const Positioned.fill(child: Twinkles(count: 4, maxSize: 10)),
                          if (!owned)
                            const Positioned.fill(
                              child: Center(child: Icon(Icons.lock_rounded, size: 46, color: Colors.white, shadows: [Shadow(color: kOutline, offset: Offset(0, 3))])),
                            ),
                        ]),
                      ),
                      const SizedBox(height: 8),
                      FittedBox(child: Ribbon(kShapes[i].name, size: 15, color: owned ? rib.$1 : const Color(0xFF6E6A92), deep: owned ? rib.$2 : const Color(0xFF3B3860))),
                      const SizedBox(height: 6),
                      Text(owned ? 'Collected' : 'Reach World $world', style: display(14, color: owned ? kStar : const Color(0xFFD9CCFF))),
                    ]),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
