import 'dart:async';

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
    final top = pad.top + 112;
    final bottom = pad.bottom + 128 + (tip != null ? 44 : 0);
    if (top != _lastTop || bottom != _lastBottom) {
      _lastTop = top;
      _lastBottom = bottom;
      WidgetsBinding.instance.addPostFrameCallback((_) => game.setInsets(top, bottom));
    }
    final ch = chapterFor(level.number);
    return Scaffold(
      backgroundColor: ch.baseColor,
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
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconSquircle(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).pop()),
              Expanded(
                child: Column(children: [
                  const SizedBox(height: 2),
                  Text(ch.name.toUpperCase(), style: eyebrow()),
                  const SizedBox(height: 4),
                  Text('Level ${level.number}', style: display(26)),
                  const SizedBox(height: 8),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (level.hard) ...[
                      Pill(
                        color: kDanger,
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        child: Text('HARD', style: label(11, weight: FontWeight.w700, spacing: 1.2)),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text('${game.moves} ${game.moves == 1 ? 'move' : 'moves'}', style: label(13.5, color: kTextDim)),
                  ]),
                ]),
              ),
              const LumensChip(),
            ]),
          ),
        ),
        // ---------------- tip banner
        if (tip != null)
          Positioned(
            left: 28,
            right: 28,
            bottom: pad.bottom + 132,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: showWin ? 0 : 1,
                duration: const Duration(milliseconds: 300),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(color: const Color(0xE614112B), borderRadius: BorderRadius.circular(16)),
                    child: Text(tip!, textAlign: TextAlign.center, style: label(14, color: kText)),
                  ),
                ),
              ),
            ),
          ),
        // ---------------- bottom tool bar
        Positioned(
          left: 16,
          right: 16,
          bottom: pad.bottom + 14,
          child: Container(
            height: 76,
            decoration: BoxDecoration(
              color: const Color(0x33000000),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: kHairline),
            ),
            child: Row(children: [
              _Tool(
                icon: Icons.undo_rounded,
                text: 'Undo',
                sub: undosLeft > 0 ? '$undosLeft free' : null,
                cost: undosLeft > 0 ? null : kUndoCost,
                onTap: game.canUndo ? _undo : null,
              ),
              _Tool(icon: Icons.refresh_rounded, text: 'Restart', onTap: _restart),
              _Tool(icon: Icons.lightbulb_outline_rounded, text: 'Hint', cost: kHintCost, onTap: _hint),
              _Tool(icon: Icons.add_rounded, text: 'Vial', cost: game.usedExtra ? null : kVialCost, onTap: game.usedExtra ? null : _addVial),
            ]),
          ),
        ),
        // ---------------- stuck banner
        if (stuck && !showWin)
          Positioned(
            left: 24,
            right: 24,
            top: pad.top + 118,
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
            bottom: pad.bottom + 138,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [
                  BoxShadow(color: Color(0x33000000), blurRadius: 20, offset: Offset(0, 8)),
                ]),
                child: Text(toast!, style: label(14.5, color: kInk, weight: FontWeight.w600)),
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
  final String text;
  final String? sub;
  final int? cost;
  final VoidCallback? onTap;
  const _Tool({required this.icon, required this.text, this.sub, this.cost, this.onTap});
  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final c = on ? kText : kTextFaint;
    return Expanded(
      child: _Pressable(
        onTap: onTap,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 25, color: c),
          const SizedBox(height: 5),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(text, style: label(12.5, color: c, weight: FontWeight.w600)),
            if (cost != null) ...[
              const SizedBox(width: 5),
              const GemIcon(size: 10),
              const SizedBox(width: 2),
              Text('$cost', style: label(12, color: on ? kTextDim : kTextFaint, weight: FontWeight.w600)),
            ] else if (sub != null) ...[
              const SizedBox(width: 5),
              Text(sub!, style: label(12, color: on ? kTextDim : kTextFaint)),
            ],
          ]),
        ]),
      ),
    );
  }
}

/// Plain tap target with a subtle press fade (no chrome).
class _Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _Pressable({required this.child, this.onTap});
  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap == null
            ? null
            : () {
                Audio.click();
                widget.onTap!();
              },
        child: AnimatedOpacity(
          opacity: _down ? 0.5 : 1,
          duration: const Duration(milliseconds: 90),
          child: AnimatedScale(scale: _down ? 0.92 : 1, duration: const Duration(milliseconds: 110), child: widget.child),
        ),
      );
}

class _Banner extends StatelessWidget {
  final String text, sub;
  final List<(String, VoidCallback)> actions;
  const _Banner({required this.text, required this.sub, required this.actions});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 36, offset: Offset(0, 14))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(text, style: display(21, color: kInk)),
        const SizedBox(height: 4),
        Text(sub, style: label(14, color: kInkSoft)),
        const SizedBox(height: 16),
        Row(children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: GlassButton(
                kind: i == 0 ? BtnKind.ink : BtnKind.soft,
                onTap: actions[i].$2,
                radius: 14,
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(child: Text(actions[i].$1, style: label(15, color: i == 0 ? Colors.white : kInk, weight: FontWeight.w600))),
              ),
            ),
          ],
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
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  Animation<double> _iv(double a, double b, [Curve c = Curves.easeOutBack]) =>
      CurvedAnimation(parent: _a, curve: Interval(a, b, curve: c));

  @override
  Widget build(BuildContext context) {
    final title = widget.last ? 'Legendary' : ['Solved', 'Brilliant', 'Perfect'][(widget.stars - 1).clamp(0, 2).toInt()];
    final fade = _iv(0.0, 0.3, Curves.easeOut);
    final pad = MediaQuery.of(context).padding;
    return AnimatedBuilder(
      animation: _a,
      builder: (_, __) => Container(
        color: Color.fromRGBO(8, 6, 24, 0.5 * fade.value),
        alignment: Alignment.bottomCenter,
        child: Transform.translate(
          offset: Offset(0, 420 * (1 - _iv(0.0, 0.42, Curves.easeOutCubic).value)),
          child: Container(
            width: double.infinity,
            margin: EdgeInsets.fromLTRB(12, 0, 12, pad.bottom + 12),
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              color: Colors.white,
              boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 50, offset: Offset(0, 16))],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Transform.scale(
                      scale: _iv(0.30 + i * 0.13, 0.58 + i * 0.13).value.clamp(0.0, 1.4).toDouble(),
                      child: Icon(Icons.star_rounded, size: 46, color: i < widget.stars ? kStarDeep : const Color(0xFFE6E4EF)),
                    ),
                  ),
              ]),
              const SizedBox(height: 10),
              Text(title, style: display(32, color: kInk)),
              const SizedBox(height: 4),
              Text(
                  widget.last ? 'Every vial in every world, sorted.' : '${widget.moves} moves${widget.hard ? '  ·  Hard level' : ''}',
                  style: label(15, color: kInkSoft)),
              const SizedBox(height: 18),
              Opacity(
                opacity: _iv(0.6, 0.85, Curves.easeOut).value,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(color: const Color(0xFFF1F0F6), borderRadius: BorderRadius.circular(40)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const GemIcon(size: 16),
                    const SizedBox(width: 6),
                    Text('+${widget.reward}', style: label(16, color: kInk, weight: FontWeight.w600)),
                  ]),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: GlassButton(
                  kind: BtnKind.ink,
                  onTap: widget.onNext,
                  radius: 18,
                  padding: const EdgeInsets.symmetric(vertical: 17),
                  child: Center(child: Text(widget.last ? 'Home' : 'Next level', style: label(17, weight: FontWeight.w600))),
                ),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: GlassButton(
                    kind: BtnKind.soft,
                    onTap: widget.onReplay,
                    radius: 16,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.replay_rounded, size: 19),
                      SizedBox(width: 6),
                      Text('Replay'),
                    ]),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GlassButton(
                    kind: BtnKind.soft,
                    onTap: widget.onHome,
                    radius: 16,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.home_rounded, size: 19),
                      SizedBox(width: 6),
                      Text('Home'),
                    ]),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
