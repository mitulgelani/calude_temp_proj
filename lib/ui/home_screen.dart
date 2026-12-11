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

  @override
  void dispose() {
    _intro.dispose();
    _bob.dispose();
    super.dispose();
  }

  int get _next => math.min(Progress.instance.unlocked, LevelBook.count);

  void _play() {
    Audio.unlock();
    Navigator.of(context).push(fadeRoute(GameScreen(levelNumber: _next))).then((_) => setState(() {}));
  }

  Widget _stagger(double from, Widget child) {
    final a = CurvedAnimation(parent: _intro, curve: Interval(from, math.min(1.0, from + 0.5), curve: Curves.easeOutBack));
    return AnimatedBuilder(
      animation: a,
      builder: (_, c) => Opacity(
        opacity: a.value.clamp(0.0, 1.0).toDouble(),
        child: Transform.translate(offset: Offset(0, 28 * (1 - a.value)), child: c),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ch = chapterFor(_next);
    final w = MediaQuery.of(context).size.width;
    final p = Progress.instance;
    final world = chapterIndexFor(_next) + 1;
    return Scaffold(
      backgroundColor: ch.baseColor,
      body: ShaderBackdrop(
        chapter: ch,
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [
                IconSquircle(icon: Icons.settings_rounded, onTap: () => showSettings(context).then((_) => setState(() {}))),
                const Spacer(),
                const LumensChip(),
              ]),
            ),
            const SizedBox(height: 26),
            _stagger(0.0, LumoraLogo(size: math.min(74.0, w * 0.18), bob: _bob)),
            const SizedBox(height: 12),
            _stagger(0.1, Text('Sort the colours. Fill the glass.', style: label(15, color: kTextDim, weight: FontWeight.w700))),
            Expanded(child: _stagger(0.18, const HeroVials())),
            _stagger(0.3, Column(children: [
              Pill(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: ch.accentColor)),
                  const SizedBox(width: 8),
                  Text('World $world  ·  ${ch.name}'),
                ]),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: math.min(300.0, w - 64),
                child: GlassButton(
                  primary: true,
                  radius: 26,
                  padding: const EdgeInsets.symmetric(vertical: 17),
                  onTap: _play,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.play_arrow_rounded, size: 30),
                    const SizedBox(width: 6),
                    Text('Play  ·  Level $_next', style: display(22, weight: FontWeight.w600)),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: math.min(300.0, w - 64),
                child: GlassButton(
                  onTap: () => Navigator.of(context).push(fadeRoute(const LevelsScreen())).then((_) => setState(() {})),
                  radius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.grid_view_rounded, size: 20),
                    const SizedBox(width: 8),
                    Text('All levels', style: display(17)),
                    const SizedBox(width: 14),
                    const Icon(Icons.star_rounded, size: 20, color: kStar),
                    const SizedBox(width: 3),
                    Text('${p.totalStars}', style: display(17, color: kStar)),
                  ]),
                ),
              ),
            ])),
            const SizedBox(height: 22),
            Text('Built by Mitul Gelani', style: label(12, color: kTextFaint, weight: FontWeight.w600)),
            const SizedBox(height: 12),
          ]),
        ),
      ),
    );
  }
}
