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
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();
  late final AnimationController _shimmer = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

  @override
  void dispose() {
    _intro.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  int get _next => math.min(Progress.instance.unlocked, LevelBook.count);

  void _play() {
    Audio.unlock();
    Navigator.of(context).push(fadeRoute(GameScreen(levelNumber: _next))).then((_) => setState(() {}));
  }

  Widget _stagger(double from, Widget child) {
    final a = CurvedAnimation(parent: _intro, curve: Interval(from, math.min(1.0, from + 0.45), curve: Curves.easeOutCubic));
    return AnimatedBuilder(
      animation: a,
      builder: (_, c) => Opacity(opacity: a.value, child: Transform.translate(offset: Offset(0, 24 * (1 - a.value)), child: c)),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ch = chapterFor(_next);
    return Scaffold(
      backgroundColor: kInk,
      body: ShaderBackdrop(
        chapter: ch,
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [
                _IconOrb(icon: Icons.tune_rounded, onTap: () => showSettings(context).then((_) => setState(() {}))),
                const Spacer(),
                const LumensChip(),
              ]),
            ),
            const SizedBox(height: 18),
            _stagger(0.0, _Title(shimmer: _shimmer)),
            const SizedBox(height: 10),
            _stagger(0.12, Text('LIQUID  ·  LIGHT  ·  SORT', style: label(12, color: kTextDim, spacing: 4))),
            Expanded(child: _stagger(0.2, const HeroVials())),
            _stagger(0.35, Column(children: [
              Text(ch.name.toUpperCase(), style: label(12, color: ch.accentColor, spacing: 4)),
              const SizedBox(height: 14),
              GlassButton(
                primary: true,
                padding: const EdgeInsets.symmetric(horizontal: 54, vertical: 18),
                onTap: _play,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.play_arrow_rounded, size: 28),
                  const SizedBox(width: 8),
                  Text('LEVEL $_next', style: label(18, color: const Color(0xFF2A1A05), spacing: 3, weight: FontWeight.w800)),
                ]),
              ),
              const SizedBox(height: 14),
              GlassButton(
                onTap: () => Navigator.of(context).push(fadeRoute(const LevelsScreen())).then((_) => setState(() {})),
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 13),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.auto_awesome_mosaic_rounded, size: 19),
                  const SizedBox(width: 8),
                  Text('ALL LEVELS', style: label(13, spacing: 2.5)),
                  const SizedBox(width: 12),
                  const Icon(Icons.star_rounded, size: 16, color: kGold),
                  const SizedBox(width: 3),
                  Text('${Progress.instance.totalStars}', style: label(13, color: kGold)),
                ]),
              ),
            ])),
            const SizedBox(height: 26),
            Text('Built by Mitul Gelani', style: label(11, color: const Color(0x73FFFFFF), spacing: 1.2, weight: FontWeight.w400)),
            const SizedBox(height: 12),
          ]),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  final Animation<double> shimmer;
  const _Title({required this.shimmer});
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final size = math.min(64.0, w * 0.15);
    return AnimatedBuilder(
      animation: shimmer,
      builder: (_, __) {
        final t = shimmer.value;
        return Stack(alignment: Alignment.center, children: [
          // soft bloom behind the word
          Text('LUMORA',
              style: display(size, spacing: size * 0.22, weight: FontWeight.w200, color: kGold.withValues(alpha: 0.55))
                  .copyWith(shadows: [Shadow(color: kGold.withValues(alpha: 0.9), blurRadius: 28)])),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) => LinearGradient(
              begin: Alignment(-1.0 + t * 3.0 - 1.0, -0.3),
              end: Alignment(-0.4 + t * 3.0 - 1.0, 0.3),
              colors: const [Color(0xFFFFD58A), Color(0xFFFFFFFF), Color(0xFFFFD58A)],
              stops: const [0.0, 0.5, 1.0],
              tileMode: TileMode.clamp,
            ).createShader(r),
            child: Text('LUMORA', style: display(size, spacing: size * 0.22, weight: FontWeight.w200)),
          ),
        ]);
      },
    );
  }
}

class _IconOrb extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _IconOrb({required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) => GlassButton(
        onTap: onTap,
        padding: const EdgeInsets.all(11),
        child: Icon(icon, size: 22),
      );
}
