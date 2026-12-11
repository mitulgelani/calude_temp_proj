import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/audio.dart';
import '../core/levels.dart';
import '../core/palette.dart';
import '../core/progress.dart';
import 'common.dart';
import 'collection_screen.dart';
import 'game_screen.dart';
import 'levels_screen.dart';
import 'settings_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);

  @override
  void dispose() {
    _intro.dispose();
    _bob.dispose();
    _pulse.dispose();
    super.dispose();
  }

  int get _next => math.min(Progress.instance.unlocked, LevelBook.count);

  void _play() {
    Audio.unlock();
    Navigator.of(context).push(fadeRoute(GameScreen(levelNumber: _next))).then((_) => setState(() {}));
  }

  void _levels() => Navigator.of(context).push(fadeRoute(const LevelsScreen())).then((_) => setState(() {}));
  void _settings() => showSettings(context).then((_) => setState(() {}));
  void _bottles() => Navigator.of(context).push(fadeRoute(const CollectionScreen())).then((_) => setState(() {}));

  Widget _stagger(double from, Widget child) {
    final a = CurvedAnimation(parent: _intro, curve: Interval(from, math.min(1.0, from + 0.5), curve: Curves.easeOutBack));
    return AnimatedBuilder(
      animation: a,
      builder: (_, c) => Opacity(
        opacity: a.value.clamp(0.0, 1.0).toDouble(),
        child: Transform.scale(scale: 0.85 + 0.15 * a.value, child: c),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ch = chapterFor(_next);
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    final p = Progress.instance;
    final world = chapterIndexFor(_next) + 1;
    return Scaffold(
      backgroundColor: kNavy,
      body: ShaderBackdrop(
        chapter: ch,
        child: Column(children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 14, 0),
              child: Row(children: [
                const LumensChip(),
                const SizedBox(width: 8),
                CreamChip(
                  icon: const Icon(Icons.star_rounded, size: 44, color: kStar, shadows: [Shadow(color: Color(0xFF8A4A00), offset: Offset(0, 2), blurRadius: 0)]),
                  child: Text('${p.totalStars}', style: display(22, color: kBrown)),
                ),
                const Spacer(),
                IconTile(icon: Icons.settings_rounded, size: 54, onTap: _settings),
              ]),
            ),
          ),
          const SizedBox(height: 22),
          _stagger(0.0, LumoraLogo(size: math.min(54.0, w * 0.135), bob: _bob)),
          Expanded(
            child: _stagger(
              0.15,
              LayoutBuilder(builder: (_, c) {
                final pw = math.min(c.maxWidth * 0.86, 360.0);
                final ph = pw * 0.32;
                final floor = (c.maxHeight - ph * 0.62) / c.maxHeight;
                return Stack(alignment: Alignment.center, children: [
                  Positioned(top: c.maxHeight * 0.02, child: LightRays(size: math.min(c.maxWidth * 1.1, c.maxHeight * 1.05), color: ch.accent2Color)),
                  Positioned(bottom: 0, child: Pedestal(width: pw, glow: ch.accentColor)),
                  Positioned.fill(child: HeroVials(floor: floor)),
                  Positioned(left: 0, right: 0, top: c.maxHeight * 0.12, bottom: ph * 0.4, child: const Twinkles(count: 9, maxSize: 13)),
                ]);
              }),
            ),
          ),
          const SizedBox(height: 14),
          _stagger(0.3, Ribbon('World $world  ·  ${ch.name}', size: 17)),
          const SizedBox(height: 12),
          _stagger(
            0.35,
            AnimatedBuilder(
              animation: _pulse,
              builder: (_, c) => Transform.scale(scale: 1 + 0.025 * Curves.easeInOut.transform(_pulse.value), child: c),
              child: SizedBox(
                width: math.min(300.0, w - 80),
                child: CandyButton(
                  candy: Candy.green,
                  radius: 32,
                  lip: 7,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shine: true,
                  onTap: _play,
                  child: Center(child: GameText('Level $_next', size: 38, outline: candyOutline(Candy.green))),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text('Built by Mitul Gelani', style: label(12, color: kTextFaint)),
          const SizedBox(height: 10),
          _Dock(onLevels: _levels, onBottles: _bottles, bottom: mq.padding.bottom),
        ]),
      ),
    );
  }
}

class _Dock extends StatelessWidget {
  final VoidCallback onLevels, onBottles;
  final double bottom;
  const _Dock({required this.onLevels, required this.onBottles, required this.bottom});

  Widget _item(IconData icon, String text, Candy candy, VoidCallback onTap) => Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconTile(icon: icon, size: 50, candy: candy, rim: false, onTap: onTap),
          const SizedBox(height: 3),
          GameText(text, size: 14),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 96 + bottom,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          top: 14,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7448F5), Color(0xFF4A22CC), Color(0xFF3A1AA8)]),
              border: Border(top: BorderSide(color: kGoldMid, width: 4)),
              boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 16, offset: Offset(0, -4))],
            ),
            padding: EdgeInsets.only(bottom: bottom, top: 4),
            child: Row(children: [
              _item(Icons.grid_view_rounded, 'Levels', Candy.blue, onLevels),
              const Expanded(child: SizedBox()),
              _item(Icons.local_drink_rounded, 'Bottles', Candy.orange, onBottles),
            ]),
          ),
        ),
        // raised active "Home" tab
        Positioned(
          top: -10,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 124,
              height: 96,
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kGoldHi, kGoldMid, kGoldLow]),
                boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, -2))],
              ),
              child: Container(
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFA27CFF), Color(0xFF6A3BEF), Color(0xFF5226DE)]),
                  border: Border(top: BorderSide(color: Color(0x88FFFFFF), width: 1.5)),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Shine(period: 5, child: _HomeGlyph()),
                  const SizedBox(height: 2),
                  const GameText('Home', size: 18),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Little castle-like "home" glyph built from the bottle motif.
class _HomeGlyph extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const Stack(alignment: Alignment.center, children: [
        Icon(Icons.home_rounded, size: 46, color: Color(0xFF1B0F52)),
        Padding(padding: EdgeInsets.only(bottom: 3), child: Icon(Icons.home_rounded, size: 42, color: Colors.white)),
      ]);
}
