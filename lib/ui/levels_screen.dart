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
      backgroundColor: kNavy,
      body: ShaderBackdrop(
        chapter: current,
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Row(children: [
                IconTile(icon: Icons.arrow_back_rounded, size: 52, onTap: () => Navigator.of(context).pop()),
                const SizedBox(width: 12),
                const GameText('Levels', size: 34),
                const Spacer(),
                const LumensChip(),
              ]),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(14, 8, 14, 40 + MediaQuery.of(context).padding.bottom),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: GoldPanel(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('WORLD ${index + 1}', style: display(14, color: const Color(0xFFD9CCFF), spacing: 1)),
                Align(alignment: Alignment.centerLeft, child: GameText(ch.name, size: 28)),
              ]),
            ),
            if (locked)
              const Icon(Icons.lock_rounded, size: 30, color: Color(0xFFD9CCFF), shadows: [Shadow(color: kOutline, offset: Offset(0, 2))])
            else
              CreamChip(
                icon: const Icon(Icons.star_rounded, size: 38, color: kStar, shadows: [Shadow(color: Color(0xFF8A4A00), offset: Offset(0, 2))]),
                child: Text('$got/${(last - first + 1) * 3}', style: display(17, color: kBrown)),
              ),
          ]),
          const SizedBox(height: 12),
          Well(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
            child: GridView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 5, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.78),
              itemCount: last - first + 1,
              itemBuilder: (_, i) => _LevelTile(n: first + i, onTap: onPlay),
            ),
          ),
        ]),
      ),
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
    Widget tile;
    if (locked) {
      tile = Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: const Color(0xFF1E0F66),
          border: Border.all(color: const Color(0xFF3B24A8), width: 2),
        ),
        alignment: Alignment.center,
        child: const Icon(Icons.lock_rounded, size: 20, color: Color(0xFF5B46C4)),
      );
    } else {
      tile = CandyButton(
        shine: current,
        onTap: () => onTap(n),
        candy: current ? Candy.green : (hard ? Candy.red : Candy.purple),
        rim: current,
        radius: 14,
        lip: 4,
        padding: EdgeInsets.zero,
        child: Center(child: GameText('$n', size: 22, outline: candyOutline(current ? Candy.green : (hard ? Candy.red : Candy.purple)))),
      );
    }
    return Column(children: [
      Expanded(child: AspectRatio(aspectRatio: 1, child: tile)),
      const SizedBox(height: 4),
      SizedBox(
        height: 14,
        child: locked
            ? null
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                    3,
                    (k) => Icon(Icons.star_rounded,
                        size: 14,
                        color: k < stars ? kStar : const Color(0xFF3B24A8),
                        shadows: k < stars ? const [Shadow(color: Color(0xFF8A4A00), offset: Offset(0, 1))] : null)),
              ),
      ),
    ]);
  }
}
