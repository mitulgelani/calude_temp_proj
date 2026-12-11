import 'dart:async';

import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';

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
    final top = pad.top + 104;
    final bottom = pad.bottom + 122 + (tip != null ? 34 : 0);
    if (top != _lastTop || bottom != _lastBottom) {
      _lastTop = top;
      _lastBottom = bottom;
      WidgetsBinding.instance.addPostFrameCallback((_) => game.setInsets(top, bottom));
    }
    final ch = chapterFor(level.number);
    return Scaffold(
      backgroundColor: kInk,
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
            padding: const EdgeInsets.fromLTRB(12, 8, 14, 0),
            child: Column(children: [
              Row(children: [
                GlassButton(
                  onTap: () => Navigator.of(context).pop(),
                  padding: const EdgeInsets.all(10),
                  child: const Icon(Icons.chevron_left_rounded, size: 26),
                ),
                Expanded(
                  child: Column(children: [
                    Text('LEVEL ${level.number}', style: display(22, spacing: 5, weight: FontWeight.w300)),
                    const SizedBox(height: 4),
                    Text(ch.name.toUpperCase(), style: label(10.5, color: ch.accentColor, spacing: 3.5)),
                  ]),
                ),
                const LumensChip(),
              ]),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (level.hard)
                  Container(
                    margin: const EdgeInsets.only(right: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: const Color(0x33FF4D6D),
                      border: Border.all(color: const Color(0x99FF6B8B)),
                    ),
                    child: Text('HARD', style: label(10.5, color: const Color(0xFFFFA3B5), spacing: 2.5)),
                  ),
                Text('MOVES  ${game.moves}', style: label(11, color: kTextDim, spacing: 2.5)),
              ]),
            ]),
          ),
        ),
        // ---------------- tip banner
        if (tip != null)
          Positioned(
            left: 24,
            right: 24,
            bottom: pad.bottom + 120,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: showWin ? 0 : 1,
                duration: const Duration(milliseconds: 300),
                child: Text(tip!, textAlign: TextAlign.center, style: label(13, color: kGold, spacing: 0.4, weight: FontWeight.w500)),
              ),
            ),
          ),
        // ---------------- bottom tool bar
        Positioned(
          left: 0,
          right: 0,
          bottom: pad.bottom + 18,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _Tool(
              icon: Icons.undo_rounded,
              label: undosLeft > 0 ? 'UNDO · $undosLeft' : 'UNDO',
              cost: undosLeft > 0 ? null : kUndoCost,
              onTap: game.canUndo ? _undo : null,
            ),
            _Tool(icon: Icons.refresh_rounded, label: 'RESTART', onTap: _restart),
            _Tool(icon: Icons.lightbulb_outline_rounded, label: 'HINT', cost: kHintCost, onTap: _hint),
            _Tool(icon: Icons.add_rounded, label: 'VIAL', cost: game.usedExtra ? null : kVialCost, onTap: game.usedExtra ? null : _addVial),
          ]),
        ),
        // ---------------- stuck banner
        if (stuck && !showWin)
          Positioned(
            left: 24,
            right: 24,
            top: pad.top + 110,
            child: _Banner(
              text: 'No moves left',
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
            bottom: pad.bottom + 130,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(color: const Color(0xE6171330), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0x40FFE3A3))),
                child: Text(toast!, style: label(13, spacing: 0.4)),
              ),
            ),
          ),
        // ---------------- win
        if (showWin)
          Positioned.fill(
            child: _WinPanel(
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
  final String label;
  final int? cost;
  final VoidCallback? onTap;
  const _Tool({required this.icon, required this.label, this.cost, this.onTap});
  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      GlassButton(onTap: onTap, padding: const EdgeInsets.all(16), child: Icon(icon, size: 26)),
      const SizedBox(height: 7),
      Text(this.label, style: TextStyle(fontSize: 10, letterSpacing: 1.8, fontWeight: FontWeight.w700, color: onTap == null ? const Color(0x59FFFFFF) : kTextDim)),
      const SizedBox(height: 2),
      SizedBox(
        height: 14,
        child: cost == null
            ? null
            : Row(mainAxisSize: MainAxisSize.min, children: [
                const GemIcon(size: 11),
                const SizedBox(width: 3),
                Text('$cost', style: const TextStyle(fontSize: 10.5, color: Color(0xFFA6F4FF), fontWeight: FontWeight.w700)),
              ]),
      ),
    ]);
  }
}

class _Banner extends StatelessWidget {
  final String text, sub;
  final List<(String, VoidCallback)> actions;
  const _Banner({required this.text, required this.sub, required this.actions});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
        color: const Color(0xEB120F26),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x55FFE3A3)),
        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 30)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(text.toUpperCase(), style: label(14, color: kGold, spacing: 3)),
        const SizedBox(height: 4),
        Text(sub, style: label(12, color: kTextDim, weight: FontWeight.w400)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final a in actions)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: GlassButton(onTap: a.$2, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9), child: Text(a.$1)),
            ),
        ]),
      ]),
    );
  }
}

class _WinPanel extends StatefulWidget {
  final int stars, moves, reward;
  final bool hard, last;
  final VoidCallback onNext, onReplay, onHome;
  const _WinPanel({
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

class _WinPanelState extends State<_WinPanel> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  Animation<double> _iv(double a, double b, [Curve c = Curves.easeOutBack]) =>
      CurvedAnimation(parent: _a, curve: Interval(a, b, curve: c));

  @override
  Widget build(BuildContext context) {
    final title = widget.last ? 'LEGENDARY' : ['SOLVED', 'BRILLIANT', 'RADIANT'][(widget.stars - 1).clamp(0, 2).toInt()];
    final fade = _iv(0.0, 0.3, Curves.easeOut);
    return AnimatedBuilder(
      animation: _a,
      builder: (_, __) => Container(
        color: Color.fromRGBO(4, 3, 10, 0.62 * fade.value),
        alignment: Alignment.center,
        child: Opacity(
          opacity: fade.value,
          child: Transform.scale(
            scale: 0.9 + 0.1 * _iv(0.0, 0.35).value,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 30),
              padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(34),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF0221B44), Color(0xF00C0A1C)]),
                border: Border.all(color: const Color(0x66FFE3A3)),
                boxShadow: [BoxShadow(color: kGoldDeep.withValues(alpha: 0.25), blurRadius: 60, spreadRadius: -10)],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: EdgeInsets.only(left: 6, right: 6, bottom: i == 1 ? 14 : 0),
                      child: Transform.scale(
                        scale: _iv(0.25 + i * 0.15, 0.55 + i * 0.15).value.clamp(0.0, 1.4).toDouble(),
                        child: Icon(
                          Icons.star_rounded,
                          size: i == 1 ? 64 : 50,
                          color: i < widget.stars ? kGold : const Color(0x30FFFFFF),
                          shadows: i < widget.stars ? [Shadow(color: kGold.withValues(alpha: 0.9), blurRadius: 24)] : null,
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 14),
                Text(title, style: display(30, spacing: 8, weight: FontWeight.w300, color: kGold)),
                const SizedBox(height: 8),
                Text(widget.last ? 'Every vial in every world, sorted.' : '${widget.moves} moves${widget.hard ? '  ·  hard level' : ''}',
                    style: label(12.5, color: kTextDim, weight: FontWeight.w400)),
                const SizedBox(height: 18),
                Opacity(
                  opacity: _iv(0.6, 0.85, Curves.easeOut).value,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const GemIcon(size: 22),
                    const SizedBox(width: 8),
                    Text('+${widget.reward}', style: label(22, color: const Color(0xFFA6F4FF), spacing: 1)),
                  ]),
                ),
                const SizedBox(height: 22),
                GlassButton(
                  primary: true,
                  onTap: widget.onNext,
                  padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
                  child: Text(widget.last ? 'HOME' : 'NEXT LEVEL', style: label(16, color: const Color(0xFF2A1A05), spacing: 3, weight: FontWeight.w800)),
                ),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  GlassButton(onTap: widget.onReplay, padding: const EdgeInsets.all(12), child: const Icon(Icons.replay_rounded)),
                  const SizedBox(width: 14),
                  GlassButton(onTap: widget.onHome, padding: const EdgeInsets.all(12), child: const Icon(Icons.home_rounded)),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

