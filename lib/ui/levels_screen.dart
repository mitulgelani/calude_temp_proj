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
      backgroundColor: kInk,
      body: ShaderBackdrop(
        chapter: current,
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 6),
              child: Row(children: [
                GlassButton(
                  onTap: () => Navigator.of(context).pop(),
                  padding: const EdgeInsets.all(10),
                  child: const Icon(Icons.chevron_left_rounded, size: 26),
                ),
                const SizedBox(width: 14),
                Text('LEVELS', style: display(22, spacing: 6)),
                const Spacer(),
                const LumensChip(),
              ]),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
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
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ch.accentColor.withValues(alpha: 0.16), ch.bottomColor.withValues(alpha: 0.55)],
        ),
        border: Border.all(color: ch.accentColor.withValues(alpha: 0.28)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(shape: BoxShape.circle, color: ch.accentColor, boxShadow: [BoxShadow(color: ch.accentColor, blurRadius: 10)]),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(ch.name.toUpperCase(), style: label(14, spacing: 3))),
          if (locked) const Icon(Icons.lock_rounded, size: 16, color: kTextDim),
          if (!locked) ...[
            const Icon(Icons.star_rounded, size: 16, color: kGold),
            const SizedBox(width: 3),
            Text('$got/${(last - first + 1) * 3}', style: label(12, color: kGold)),
          ],
        ]),
        const SizedBox(height: 4),
        Text('Levels $first–$last', style: label(11, color: kTextDim, weight: FontWeight.w400)),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.86),
          itemCount: last - first + 1,
          itemBuilder: (_, i) => _LevelOrb(n: first + i, color: ch.accentColor, onTap: onPlay),
        ),
      ]),
    );
  }
}

class _LevelOrb extends StatelessWidget {
  final int n;
  final Color color;
  final void Function(int) onTap;
  const _LevelOrb({required this.n, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Progress.instance;
    final locked = n > p.unlocked;
    final current = n == p.unlocked;
    final stars = p.stars[n] ?? 0;
    final hard = LevelBook.get(n).hard;
    return GestureDetector(
      onTap: locked ? null : () => onTap(n),
      child: Column(children: [
        Expanded(
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.3, -0.4),
                  colors: locked
                      ? [const Color(0x22FFFFFF), const Color(0x0AFFFFFF)]
                      : current
                          ? [const Color(0xFFFFF1CF), kGoldDeep]
                          : [color.withValues(alpha: 0.75), color.withValues(alpha: 0.22)],
                ),
                border: Border.all(color: hard && !locked ? const Color(0xFFFF6B8B) : const Color(0x40FFFFFF), width: hard ? 1.6 : 1),
                boxShadow: current ? [BoxShadow(color: kGold.withValues(alpha: 0.6), blurRadius: 16)] : null,
              ),
              alignment: Alignment.center,
              child: locked
                  ? const Icon(Icons.lock_outline_rounded, size: 15, color: Color(0x66FFFFFF))
                  : Text('$n', style: label(14, color: current ? const Color(0xFF2A1A05) : kText, spacing: 0, weight: FontWeight.w700)),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
              3, (k) => Icon(Icons.star_rounded, size: 11, color: k < stars ? kGold : const Color(0x26FFFFFF))),
        ),
      ]),
    );
  }
}
