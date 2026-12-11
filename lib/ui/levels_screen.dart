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
                Text('Levels', style: display(26)),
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
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        color: const Color(0x24000000),
        border: Border.all(color: kHairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: locked ? kTextFaint : ch.accentColor)),
          const SizedBox(width: 8),
          Text('WORLD ${index + 1}', style: eyebrow()),
          const Spacer(),
          if (locked) ...[
            const Icon(Icons.lock_outline_rounded, size: 14, color: kTextFaint),
            const SizedBox(width: 5),
            Text('Levels $first–$last', style: label(13, color: kTextFaint)),
          ] else ...[
            const Icon(Icons.star_rounded, size: 15, color: kStar),
            const SizedBox(width: 4),
            Text('$got / ${(last - first + 1) * 3}', style: label(13, color: kTextDim, weight: FontWeight.w600)),
          ],
        ]),
        const SizedBox(height: 6),
        Text(ch.name, style: display(26, color: locked ? kTextDim : kText)),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, mainAxisSpacing: 12, crossAxisSpacing: 10, childAspectRatio: 0.8),
          itemCount: last - first + 1,
          itemBuilder: (_, i) => _LevelTile(n: first + i, onTap: onPlay),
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
    final Color bg;
    final Color fg;
    Border? border;
    List<BoxShadow>? shadow;
    if (current) {
      bg = Colors.white;
      fg = kInk;
      shadow = const [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6))];
    } else if (locked) {
      bg = Colors.transparent;
      fg = const Color(0x4DFFFFFF);
      border = Border.all(color: const Color(0x1AFFFFFF));
    } else {
      bg = const Color(0x1FFFFFFF);
      fg = kText;
      border = Border.all(color: kHairline);
    }
    return GestureDetector(
      onTap: locked ? null : () => onTap(n),
      child: Column(children: [
        Expanded(
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: bg, border: border, boxShadow: shadow),
                alignment: Alignment.center,
                child: Text('$n', style: label(18, color: fg, weight: FontWeight.w600).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
              ),
            ),
            if (hard)
              Positioned(
                right: 6,
                top: 6,
                child: Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: locked ? const Color(0x66FF4D6A) : kDanger)),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 10,
          child: locked
              ? null
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                      3,
                      (k) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1.5),
                            child: Icon(Icons.star_rounded, size: 10, color: k < stars ? kStar : const Color(0x33FFFFFF)),
                          )),
                ),
        ),
      ]),
    );
  }
}
