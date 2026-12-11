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
                IconSquircle(icon: Icons.tune_rounded, onTap: () => showSettings(context).then((_) => setState(() {}))),
                const Spacer(),
                const LumensChip(),
              ]),
            ),
            const SizedBox(height: 30),
            _stagger(0.0, LumoraLogo(size: math.min(64.0, w * 0.16), bob: _bob)),
            const SizedBox(height: 14),
            _stagger(0.1, Text('Sort the colours. Fill the glass.', style: label(15.5, color: kTextDim))),
            Expanded(child: _stagger(0.18, const HeroVials())),
            _stagger(0.3, Column(children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: ch.accentColor)),
                const SizedBox(width: 8),
                Text('WORLD $world  ·  ${ch.name.toUpperCase()}', style: eyebrow()),
              ]),
              const SizedBox(height: 16),
              SizedBox(
                width: math.min(320.0, w - 56),
                child: GlassButton(
                  primary: true,
                  radius: 20,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  onTap: _play,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('Play', style: label(19, color: kInk, weight: FontWeight.w600)),
                    const SizedBox(width: 10),
                    Text('Level $_next', style: label(19, color: kInkSoft, weight: FontWeight.w500)),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: math.min(320.0, w - 56),
                child: GlassButton(
                  onTap: () => Navigator.of(context).push(fadeRoute(const LevelsScreen())).then((_) => setState(() {})),
                  radius: 20,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('All levels', style: label(16.5, weight: FontWeight.w600)),
                    const SizedBox(width: 12),
                    Container(width: 1, height: 14, color: kHairlineStrong),
                    const SizedBox(width: 12),
                    const Icon(Icons.star_rounded, size: 17, color: kStar),
                    const SizedBox(width: 4),
                    Text('${p.totalStars}', style: label(16.5, color: kTextDim, weight: FontWeight.w600)),
                  ]),
                ),
              ),
            ])),
            const SizedBox(height: 22),
            Text('Built by Mitul Gelani', style: label(12, color: kTextFaint)),
            const SizedBox(height: 12),
          ]),
        ),
      ),
    );
  }
}
