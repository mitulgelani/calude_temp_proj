import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/audio.dart';
import '../core/levels.dart';
import '../core/palette.dart';
import '../core/progress.dart';
import 'common.dart';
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
                ]);
              }),
            ),
          ),
          const SizedBox(height: 14),
          _stagger(0.3, GameText('WORLD $world  ·  ${ch.name.toUpperCase()}', size: 16, outline: const Color(0xFF120A40))),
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
                  onTap: _play,
                  child: Center(child: GameText('Level $_next', size: 38, outline: candyOutline(Candy.green))),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text('Built by Mitul Gelani', style: label(12, color: kTextFaint)),
          const SizedBox(height: 10),
          _Dock(onLevels: _levels, onSettings: _settings, bottom: mq.padding.bottom),
        ]),
      ),
    );
  }
}

class _Dock extends StatelessWidget {
  final VoidCallback onLevels, onSettings;
  final double bottom;
  const _Dock({required this.onLevels, required this.onSettings, required this.bottom});

  Widget _item(IconData icon, String text, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Audio.click();
            onTap();
          },
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 34, color: Colors.white, shadows: const [Shadow(color: Color(0xFF1B0F52), offset: Offset(0, 3))]),
            const SizedBox(height: 2),
            GameText(text, size: 15),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 84 + bottom,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          top: 10,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6E40F2), Color(0xFF4A22CC)]),
              border: Border(top: BorderSide(color: kGoldMid, width: 4)),
              boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 16, offset: Offset(0, -4))],
            ),
            padding: EdgeInsets.only(bottom: bottom),
            child: Row(children: [
              _item(Icons.grid_view_rounded, 'Levels', onLevels),
              const Expanded(child: SizedBox()),
              _item(Icons.tune_rounded, 'Settings', onSettings),
            ]),
          ),
        ),
        // raised active "Home" tab
        Positioned(
          top: -8,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 118,
              height: 84,
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kGoldHi, kGoldMid]),
              ),
              child: Container(
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9A72FF), Color(0xFF6A3BEF)]),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.home_rounded, size: 40, color: Colors.white, shadows: [Shadow(color: Color(0xFF1B0F52), offset: Offset(0, 3))]),
                  GameText('Home', size: 17),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
