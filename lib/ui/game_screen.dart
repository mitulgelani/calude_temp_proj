import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';

import '../core/audio.dart';
import '../core/levels.dart';
import '../core/palette.dart';
import '../core/progress.dart';
import '../game/lumora_game.dart';
import 'common.dart';

const int kHintCost = 40;
const int kVialCost = 60;
const int kFreeUndos = 5;
const int kUndoCost = 5;

class GameScreen extends StatefulWidget {
  final int levelNumber;
  const GameScreen({super.key, required this.levelNumber});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late LevelDef level;
  late LumoraGame game;
  int undosLeft = kFreeUndos;
  bool showWin = false;
  bool stuck = false;
  int winStars = 0, winMoves = 0, winReward = 0;
  int? _heldLumens;
  String? toast;
  Timer? _toastTimer;
  String? tip;
  double _lastTop = -1, _lastBottom = -1;

  @override
  void initState() {
    super.initState();
    level = LevelBook.get(widget.levelNumber);
    game = LumoraGame(level: level, onWin: _onWin, onChanged: _onChanged, onStuck: _onStuck);
    tip = _tipFor(level.number);
    if (level.number == 1) {
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted) game.tutorialHint();
      });
    }
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  String? _tipFor(int n) {
    if ((Progress.instance.stars[n] ?? 0) > 0) return null;
    if (n == 1) return 'Tap a vial, then tap another to pour.';
    if (n == 2) return 'Liquid only pours onto the same colour, or into an empty vial.';
    if (n == 10) return 'Every 10th level is HARD. Double lumens if you crack it.';
    final firstHidden = LevelBook.levels.firstWhere((l) => l.hiddenCount > 0, orElse: () => LevelBook.get(1)).number;
    if (n == firstHidden) return 'Mystery ink hides its colour until it reaches the top.';
    final firstOne = LevelBook.levels.firstWhere((l) => l.vials.where((v) => v.isEmpty).length == 1 && l.number > 1, orElse: () => LevelBook.get(1)).number;
    if (n == firstOne) return 'Only one empty vial here. Think two pours ahead.';
    return null;
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {
      stuck = false;
      if (game.moves > 0 && level.number > 2) tip = null;
    });
    if (level.number == 1 && game.idle && !game.won) {
      Future.delayed(const Duration(milliseconds: 350), () {
        if (mounted && game.idle && !game.won) game.tutorialHint();
      });
    }
  }

  void _onStuck() {
    if (!mounted) return;
    setState(() => stuck = true);
  }

  void _onWin(int stars, int moves) {
    _heldLumens = Progress.instance.lumens;
    final reward = Progress.instance.completeLevel(level.number, stars, hard: level.hard, maxLevel: LevelBook.count);
    if (level.number == 1) Progress.instance.setFlag('tut', true);
    setState(() {
      showWin = true;
      winStars = stars;
      winMoves = moves;
      winReward = reward;
      tip = null;
    });
  }

  void _toast(String s) {
    _toastTimer?.cancel();
    setState(() => toast = s);
    _toastTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => toast = null);
    });
  }

  void _undo() {
    if (!game.canUndo) return;
    if (undosLeft <= 0) {
      if (!Progress.instance.spend(kUndoCost)) {
        _toast('Not enough lumens');
        return;
      }
    } else {
      undosLeft--;
    }
    game.undo();
    setState(() {});
  }

  void _hint() {
    if (Progress.instance.lumens < kHintCost) {
      _toast('Hints cost $kHintCost lumens');
      return;
    }
    if (game.showHint()) {
      Progress.instance.spend(kHintCost);
    } else {
      _toast('Finish the current pour first');
    }
  }

  void _addVial() {
    if (game.usedExtra) {
      _toast('One extra vial per level');
      return;
    }
    if (!Progress.instance.spend(kVialCost)) {
      _toast('An extra vial costs $kVialCost lumens');
      return;
    }
    game.addVial();
    setState(() {});
  }

  void _restart() {
    game.restart();
    setState(() {
      undosLeft = kFreeUndos;
      stuck = false;
    });
  }

  void _next() {
    final n = level.number + 1;
    if (n > LevelBook.count) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(fadeRoute(GameScreen(levelNumber: n)));
  }

  void _replay() {
    Navigator.of(context).pushReplacement(fadeRoute(GameScreen(levelNumber: level.number)));
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).padding;
    final top = pad.top + 128;
    final bottom = pad.bottom + 136 + (tip != null ? 56 : 0);
    if (top != _lastTop || bottom != _lastBottom) {
      _lastTop = top;
      _lastBottom = bottom;
      WidgetsBinding.instance.addPostFrameCallback((_) => game.setInsets(top, bottom));
    }
    final ch = chapterFor(level.number);
    return Scaffold(
      backgroundColor: kNavy,
      body: Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => game.tap(d.localPosition),
            child: GameWidget(game: game),
          ),
        ),
        // ---------------- top HUD
        Positioned(
          left: 0,
          right: 0,
          top: pad.top,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Column(children: [
              Row(children: [
                IconTile(icon: Icons.arrow_back_rounded, size: 52, onTap: () => Navigator.of(context).pop()),
                const Spacer(),
                LumensChip(value: _heldLumens),
              ]),
              const SizedBox(height: 4),
              AnimatedOpacity(
                opacity: showWin ? 0 : 1,
                duration: const Duration(milliseconds: 250),
                child: Column(children: [
              Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                Shine(period: 6, child: LevelPlate('Level ${level.number}')),
                if (level.hard)
                  Positioned(
                    right: -34,
                    top: -10,
                    child: Transform.rotate(
                      angle: 0.18,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(9, 3, 9, 5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFF5A5A), Color(0xFFC8102E)]),
                          border: Border.all(color: kGoldMid, width: 2),
                          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
                        ),
                        child: const GameText('HARD', size: 15, outline: Color(0xFF5E0812)),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 6),
              GameText('${ch.name}  ·  ${game.moves} ${game.moves == 1 ? 'move' : 'moves'}', size: 15, color: const Color(0xFFD9CCFF)),
                ]),
              ),
            ]),
          ),
        ),
        // ---------------- tip
        if (tip != null)
          Positioned(
            left: 20,
            right: 20,
            bottom: pad.bottom + 140,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: showWin ? 0 : 1,
                duration: const Duration(milliseconds: 300),
                child: GameText(tip!, size: 22, outline: const Color(0xFF3A0F2E)),
              ),
            ),
          ),
        // ---------------- toolbar dock
        Positioned(
          left: 0,
          right: 0,
          bottom: pad.bottom + 16,
          child: Center(
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(34),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A2F9A), Color(0xFF1B1F72)]),
                border: Border.all(color: const Color(0xFF3B44C2), width: 2),
                boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 18, offset: Offset(0, 8))],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _Tool(icon: Icons.undo_rounded, badge: undosLeft > 0 ? '$undosLeft' : null, cost: undosLeft > 0 ? null : kUndoCost, onTap: game.canUndo ? _undo : null),
                _Tool(icon: Icons.refresh_rounded, onTap: _restart),
                _Tool(icon: Icons.lightbulb_rounded, cost: kHintCost, onTap: _hint),
                _Tool(icon: Icons.add_rounded, cost: game.usedExtra ? null : kVialCost, onTap: game.usedExtra ? null : _addVial),
              ]),
            ),
          ),
        ),
        // ---------------- stuck banner
        if (stuck && !showWin)
          Positioned(
            left: 22,
            right: 22,
            top: pad.top + 150,
            child: _Banner(
              text: 'No moves left!',
              sub: 'Undo, restart or add a vial',
              actions: [
                if (game.canUndo) ('Undo', _undo),
                ('Restart', _restart),
                if (!game.usedExtra) ('+ Vial', _addVial),
              ],
            ),
          ),
        // ---------------- toast
        if (toast != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: pad.bottom + 150,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, kCream, kCreamLow]),
                  border: Border.all(color: const Color(0x66804010), width: 1.5),
                  boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 6))],
                ),
                child: Text(toast!, style: display(18, color: kBrown)),
              ),
            ),
          ),
        // ---------------- win
        if (showWin)
          Positioned.fill(
            child: _WinPanel(
              fromLumens: _heldLumens ?? Progress.instance.lumens,
              level: level.number,
              stars: winStars,
              moves: winMoves,
              reward: winReward,
              hard: level.hard,
              last: level.number >= LevelBook.count,
              onNext: _next,
              onReplay: _replay,
              onHome: () => Navigator.of(context).pop(),
            ),
          ),
      ]),
    );
  }
}

class _Tool extends StatelessWidget {
  final IconData icon;
  final String? badge;
  final int? cost;
  final VoidCallback? onTap;
  const _Tool({required this.icon, this.badge, this.cost, this.onTap});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Stack(clipBehavior: Clip.none, children: [
        IconTile(icon: icon, size: 64, onTap: onTap),
        if (badge != null) Positioned(right: -8, bottom: -6, child: CountBadge(badge!)),
        if (cost != null) Positioned(left: 0, right: 0, bottom: -12, child: Center(child: PriceTag(cost!))),
      ]),
    );
  }
}

class _Banner extends StatelessWidget {
  final String text, sub;
  final List<(String, VoidCallback)> actions;
  const _Banner({required this.text, required this.sub, required this.actions});
  @override
  Widget build(BuildContext context) {
    return GoldPanel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        GameText(text, size: 30),
        const SizedBox(height: 4),
        Text(sub, style: label(15, color: const Color(0xFFE3DAFF))),
        const SizedBox(height: 14),
        Row(children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: CandyButton(
                candy: i == 0 ? Candy.green : Candy.blue,
                onTap: actions[i].$2,
                radius: 18,
                lip: 5,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Center(child: GameText(actions[i].$1, size: 19, outline: candyOutline(i == 0 ? Candy.green : Candy.blue))),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}

class _WinPanel extends StatefulWidget {
  final int level, stars, moves, reward, fromLumens;
  final bool hard, last;
  final VoidCallback onNext, onReplay, onHome;
  const _WinPanel({
    required this.fromLumens,
    required this.level,
    required this.stars,
    required this.moves,
    required this.reward,
    required this.hard,
    required this.last,
    required this.onNext,
    required this.onReplay,
    required this.onHome,
  });
  @override
  State<_WinPanel> createState() => _WinPanelState();
}

class _WinPanelState extends State<_WinPanel> with TickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();
  late final AnimationController _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  final _pileKey = GlobalKey();
  final _chipKey = GlobalKey();
  Offset? _from, _to;
  static const _n = 8;
  int _landed = 0;

  @override
  void initState() {
    super.initState();
    _fly.addListener(_tickFly);
    Future.delayed(const Duration(milliseconds: 1250), () {
      if (!mounted) return;
      final pb = _pileKey.currentContext?.findRenderObject() as RenderBox?;
      final cb = _chipKey.currentContext?.findRenderObject() as RenderBox?;
      final me = context.findRenderObject() as RenderBox?;
      if (pb == null || cb == null || me == null) return;
      _from = me.globalToLocal(pb.localToGlobal(pb.size.center(Offset.zero)));
      _to = me.globalToLocal(cb.localToGlobal(const Offset(20, 23)));
      _fly.forward();
    });
  }

  double _gemT(int i) => ((_fly.value - i * 0.06) / 0.52).clamp(0.0, 1.0).toDouble();

  void _tickFly() {
    var landed = 0;
    for (var i = 0; i < _n; i++) {
      if (_gemT(i) >= 1) landed++;
    }
    if (landed != _landed) {
      for (var k = _landed; k < landed; k++) {
        Audio.coin();
      }
      setState(() => _landed = landed);
    }
  }

  @override
  void dispose() {
    _a.dispose();
    _fly.dispose();
    super.dispose();
  }

  Animation<double> _iv(double a, double b, [Curve c = Curves.easeOutBack]) => CurvedAnimation(parent: _a, curve: Interval(a, b, curve: c));

  @override
  Widget build(BuildContext context) {
    final title = widget.last ? 'LEGENDARY!' : ['SOLVED!', 'GREAT!', 'PERFECT!'][(widget.stars - 1).clamp(0, 2).toInt()];
    final fade = _iv(0.0, 0.25, Curves.easeOut);
    final w = MediaQuery.of(context).size.width;
    return AnimatedBuilder(
      animation: Listenable.merge([_a, _fly]),
      builder: (_, __) => Stack(children: [
        Positioned.fill(child: Container(color: Color.fromRGBO(4, 3, 18, 0.72 * fade.value))),
        if (_a.value > 0.15) const Positioned.fill(child: Confetti()),
        Positioned(
          top: MediaQuery.of(context).padding.top + 10,
          right: 12,
          child: AnimatedScale(
            scale: _landed > 0 && _landed < _n ? 1.08 : 1.0,
            duration: const Duration(milliseconds: 90),
            child: KeyedSubtree(key: _chipKey, child: LumensChip(value: widget.fromLumens + (widget.reward * _landed / _n).round())),
          ),
        ),
        Center(
          child: Transform.scale(
            scale: 0.6 + 0.4 * _iv(0.0, 0.4).value,
            child: Opacity(
              opacity: fade.value,
              child: SizedBox(
                width: math.min(w - 36, 380.0),
                child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: GoldPanel(
                      radius: 38,
                      padding: const EdgeInsets.fromLTRB(18, 58, 18, 20),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Transform.scale(
                          scale: _iv(0.2, 0.5).value.clamp(0.0, 1.3).toDouble(),
                          child: Shine(period: 2.6, child: GameText(title, size: 52, gradient: const [Color(0xFFFFF27A), Color(0xFFFFC21F), Color(0xFFFF8A00)], outline: const Color(0xFF6B2A05), outerStroke: Colors.white)),
                        ),
                        const SizedBox(height: 10),
                        Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                        const Positioned(left: -20, right: -20, top: -14, bottom: -10, child: Twinkles(count: 6, maxSize: 12, color: Color(0xFFFFF3B0))),
                        Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          for (var i = 0; i < 3; i++)
                            Padding(
                              padding: EdgeInsets.only(left: 2, right: 2, bottom: i == 1 ? 12 : 0),
                              child: Transform.scale(
                                scale: _iv(0.32 + i * 0.12, 0.58 + i * 0.12).value.clamp(0.0, 1.4).toDouble(),
                                child: _BigStar(size: i == 1 ? 70 : 56, on: i < widget.stars),
                              ),
                            ),
                        ]),
                        ]),
                        const SizedBox(height: 6),
                        Text(widget.last ? 'Every vial in every world, sorted.' : '${widget.moves} moves${widget.hard ? '  ·  Hard level' : ''}', style: display(17, color: const Color(0xFFE3DAFF))),
                        const SizedBox(height: 4),
                        // reward on a pedestal
                        SizedBox(
                          height: 150,
                          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                            const Positioned(top: -30, child: LightRays(size: 230, color: Color(0xFFC9B2FF))),
                            const Positioned(bottom: 0, child: Pedestal(width: 230, rays: false)),
                            Positioned(
                              bottom: 42,
                              child: Opacity(
                                opacity: _iv(0.55, 0.8, Curves.easeOut).value,
                                child: Transform.translate(
                                  offset: Offset(0, 20 * (1 - _iv(0.55, 0.85).value)),
                                  child: Opacity(opacity: _fly.value > 0 ? 0.35 : 1, child: _GemPile(key: _pileKey)),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 18,
                              right: 50,
                              child: Opacity(opacity: _iv(0.65, 0.9, Curves.easeOut).value, child: GameText('+${widget.reward}', size: 36)),
                            ),
                          ]),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: CandyButton(
                            candy: Candy.green,
                            onTap: widget.onNext,
                            radius: 30,
                            lip: 7,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shine: true,
                            child: Center(child: GameText(widget.last ? 'Home' : 'Continue', size: 34, outline: candyOutline(Candy.green))),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: 210,
                          child: CandyButton(
                            candy: Candy.orange,
                            onTap: widget.onReplay,
                            radius: 24,
                            lip: 6,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              const Icon(Icons.replay_rounded, size: 26),
                              const SizedBox(width: 6),
                              GameText('Replay', size: 24, outline: candyOutline(Candy.orange)),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  HeaderTab('Level ${widget.level}', size: 34),
                  Positioned(right: -6, top: 30, child: CloseButtonCandy(onTap: widget.onHome)),
                ]),
              ),
            ),
          ),
        ),
        if (_from != null && _to != null && _fly.value > 0)
          for (var i = 0; i < _n; i++)
            if (_gemT(i) > 0 && _gemT(i) < 1)
              Builder(builder: (_) {
                final t = Curves.easeInCubic.transform(_gemT(i));
                final spread = Offset(math.cos(i * 2.4) * 40, math.sin(i * 2.4) * 24);
                final start = _from! + spread * (1 - _gemT(i));
                final ctrl = Offset((start.dx + _to!.dx) / 2 - 60, math.min(start.dy, _to!.dy) - 80);
                final p = Offset(
                  (1 - t) * (1 - t) * start.dx + 2 * (1 - t) * t * ctrl.dx + t * t * _to!.dx,
                  (1 - t) * (1 - t) * start.dy + 2 * (1 - t) * t * ctrl.dy + t * t * _to!.dy,
                );
                final sz = 34.0 - 12 * t;
                return Positioned(left: p.dx - sz / 2, top: p.dy - sz / 2, child: IgnorePointer(child: GemIcon(size: sz)));
              }),
      ]),
    );
  }
}

class _GemPile extends StatelessWidget {
  const _GemPile({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 120,
        height: 80,
        child: Stack(children: [
          Positioned(left: 6, bottom: 0, child: GemIcon(size: 46)),
          Positioned(right: 4, bottom: 2, child: GemIcon(size: 44)),
          Positioned(left: 36, bottom: 8, child: GemIcon(size: 58)),
          Positioned(left: 24, top: 0, child: GemIcon(size: 34)),
          Positioned(right: 22, top: 6, child: GemIcon(size: 30)),
        ]),
      );
}

class _BigStar extends StatelessWidget {
  final double size;
  final bool on;
  const _BigStar({required this.size, required this.on});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        Transform.translate(offset: Offset(0, size * 0.06), child: Icon(Icons.star_rounded, size: size * 1.12, color: on ? const Color(0xFF7A3A00) : const Color(0xFF1E0F66))),
        Icon(Icons.star_rounded, size: size * 1.12, color: on ? const Color(0xFF7A3A00) : const Color(0xFF1E0F66)),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: on ? const [Color(0xFFFFF59A), kStar, kStarDeep] : const [Color(0xFF4A2FC0), Color(0xFF3A22A8), Color(0xFF2E1990)],
          ).createShader(r),
          child: Icon(Icons.star_rounded, size: size),
        ),
        if (on)
          Positioned(
            left: size * 0.32,
            top: size * 0.28,
            child: Container(width: size * 0.12, height: size * 0.08, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(size))),
          ),
      ]),
    );
  }
}
