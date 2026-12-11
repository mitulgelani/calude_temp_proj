import 'package:flutter/material.dart';

import '../core/levels.dart';
import '../core/palette.dart';
import '../core/progress.dart';
import 'common.dart';
import 'game_screen.dart';

class LevelsScreen extends StatefulWidget {
  const LevelsScreen({super.key});
  @override
  State<LevelsScreen> createState() => _LevelsScreenState();
}

class _LevelsScreenState extends State<LevelsScreen> {
  late final ScrollController _scroll;

  @override
  void initState() {
    super.initState();
    // open on the player's current chapter
    final ch = chapterIndexFor(Progress.instance.unlocked);
    _scroll = ScrollController(initialScrollOffset: ch * 520.0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chapters = (LevelBook.count / kLevelsPerChapter).ceil();
    final current = chapterFor(Progress.instance.unlocked);
    return Scaffold(
      backgroundColor: current.baseColor,
      body: ShaderBackdrop(
        chapter: current,
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Row(children: [
                IconSquircle(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).pop()),
                const SizedBox(width: 14),
                Text('Levels', style: display(28).copyWith(shadows: softTextShadow)),
                const Spacer(),
                const LumensChip(),
              ]),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
                itemCount: chapters,
                itemBuilder: (_, c) => _ChapterCard(index: c, onPlay: _open),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  void _open(int n) {
    Navigator.of(context).push(fadeRoute(GameScreen(levelNumber: n))).then((_) => setState(() {}));
  }
}

class _ChapterCard extends StatelessWidget {
  final int index;
  final void Function(int) onPlay;
  const _ChapterCard({required this.index, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    final first = index * kLevelsPerChapter + 1;
    final last = (first + kLevelsPerChapter - 1).clamp(1, LevelBook.count).toInt();
    final ch = chapterFor(first);
    final p = Progress.instance;
    final locked = first > p.unlocked;
    var got = 0;
    for (var n = first; n <= last; n++) {
      got += p.stars[n] ?? 0;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: const Color(0x1FFFFFFF),
        border: Border.all(color: const Color(0x2EFFFFFF), width: 1.2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // world banner painted in the world's own colours
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [ch.bottomColor, ch.accent2Color, ch.accentColor],
            ),
          ),
          child: Row(children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('World ${index + 1}', style: label(12.5, color: kTextDim, weight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(ch.name, style: display(23).copyWith(shadows: softTextShadow)),
            ]),
            const Spacer(),
            if (locked)
              Pill(child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.lock_rounded, size: 14, color: Colors.white),
                const SizedBox(width: 4),
                Text('Levels $first–$last'),
              ]))
            else
              Pill(
                color: const Color(0x33000000),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.star_rounded, size: 16, color: kStar),
                  const SizedBox(width: 3),
                  Text('$got/${(last - first + 1) * 3}'),
                ]),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: GridView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.82),
            itemCount: last - first + 1,
            itemBuilder: (_, i) => _LevelTile(n: first + i, onTap: onPlay),
          ),
        ),
      ]),
    );
  }
}

class _LevelTile extends StatelessWidget {
  final int n;
  final void Function(int) onTap;
  const _LevelTile({required this.n, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Progress.instance;
    final locked = n > p.unlocked;
    final current = n == p.unlocked;
    final stars = p.stars[n] ?? 0;
    final hard = LevelBook.get(n).hard;
    final Widget tile;
    if (current) {
      tile = Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: kCoralLip,
          boxShadow: [BoxShadow(color: kPink.withValues(alpha: 0.6), blurRadius: 16, offset: const Offset(0, 4))],
        ),
        padding: const EdgeInsets.only(bottom: 4),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kCoral, kPink]),
            border: Border.all(color: const Color(0x66FFFFFF), width: 1.2),
          ),
          alignment: Alignment.center,
          child: Text('$n', style: display(20, weight: FontWeight.w700)),
        ),
      );
    } else if (locked) {
      tile = Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: const Color(0x14FFFFFF), border: Border.all(color: const Color(0x1FFFFFFF))),
        alignment: Alignment.center,
        child: const Icon(Icons.lock_rounded, size: 17, color: Color(0x66FFFFFF)),
      );
    } else {
      tile = Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white,
          boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 8, offset: Offset(0, 3))],
        ),
        alignment: Alignment.center,
        child: Text('$n', style: display(20, color: kInk, weight: FontWeight.w700)),
      );
    }
    return GestureDetector(
      onTap: locked ? null : () => onTap(n),
      child: Column(children: [
        Expanded(
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: tile),
            if (hard && !locked)
              Positioned(
                right: -3,
                top: -4,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(color: Color(0xFFFF3D6E), shape: BoxShape.circle),
                  child: const Icon(Icons.local_fire_department_rounded, size: 12, color: Colors.white),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (k) => Icon(Icons.star_rounded, size: 12, color: k < stars ? kStar : const Color(0x33FFFFFF))),
        ),
      ]),
    );
  }
}
