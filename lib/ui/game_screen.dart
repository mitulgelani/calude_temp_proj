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
            child: Column(children: [
              Row(children: [
                IconSquircle(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).pop()),
                Expanded(
                  child: Column(children: [
                    Text('Level ${level.number}', style: display(28, weight: FontWeight.w600).copyWith(shadows: softTextShadow)),
                    const SizedBox(height: 2),
                    Text(ch.name, style: label(13, color: kTextDim, weight: FontWeight.w800)),
                  ]),
                ),
                const LumensChip(),
              ]),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (level.hard) ...[
                  Pill(
                    color: const Color(0xFFFF3D6E),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.local_fire_department_rounded, size: 15, color: Colors.white),
                      const SizedBox(width: 4),
                      Text('Hard', style: label(12.5, weight: FontWeight.w900)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                ],
                Pill(child: Text('${game.moves} ${game.moves == 1 ? 'move' : 'moves'}')),
              ]),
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
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    decoration: BoxDecoration(color: const Color(0xF2FFFFFF), borderRadius: BorderRadius.circular(18), boxShadow: const [
                      BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 6)),
                    ]),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.tips_and_updates_rounded, size: 18, color: kCoral),
                      const SizedBox(width: 8),
                      Flexible(child: Text(tip!, textAlign: TextAlign.center, style: label(13.5, color: kInk, weight: FontWeight.w800))),
                    ]),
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
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
            decoration: BoxDecoration(
              color: const Color(0x24FFFFFF),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0x33FFFFFF), width: 1.2),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _Tool(
                icon: Icons.undo_rounded,
                label: 'Undo',
                badge: undosLeft > 0 ? '$undosLeft' : null,
                cost: undosLeft > 0 ? null : kUndoCost,
                onTap: game.canUndo ? _undo : null,
              ),
              _Tool(icon: Icons.refresh_rounded, label: 'Restart', onTap: _restart),
              _Tool(icon: Icons.lightbulb_rounded, label: 'Hint', cost: kHintCost, onTap: _hint),
              _Tool(icon: Icons.add_rounded, label: 'Vial', cost: game.usedExtra ? null : kVialCost, onTap: game.usedExtra ? null : _addVial),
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
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(color: const Color(0xF21B1640), borderRadius: BorderRadius.circular(20), boxShadow: const [
                  BoxShadow(color: Color(0x40000000), blurRadius: 18, offset: Offset(0, 6)),
                ]),
                child: Text(toast!, style: label(14, weight: FontWeight.w800)),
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
  final String? badge;
  final int? cost;
  final VoidCallback? onTap;
  const _Tool({required this.icon, required this.label, this.badge, this.cost, this.onTap});
  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Stack(clipBehavior: Clip.none, children: [
        GlassButton(onTap: onTap, radius: 18, padding: const EdgeInsets.all(13), child: Icon(icon, size: 26)),
        if (badge != null)
          Positioned(
            right: -5,
            top: -5,
            child: Container(
              constraints: const BoxConstraints(minWidth: 20),
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), boxShadow: const [
                BoxShadow(color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 2)),
              ]),
              child: Text(badge!, style: label(11.5, color: kInk, weight: FontWeight.w900)),
            ),
          ),
      ]),
      const SizedBox(height: 5),
      SizedBox(
        height: 17,
        child: cost == null
            ? Text(this.label, style: label(12.5, color: on ? kTextDim : kTextFaint, weight: FontWeight.w800))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                const GemIcon(size: 13),
                const SizedBox(width: 3),
                Text('$cost', style: label(12.5, color: on ? Colors.white : kTextFaint, weight: FontWeight.w900)),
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
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 30, offset: Offset(0, 12))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(text, style: display(21, color: kInk)),
        const SizedBox(height: 4),
        Text(sub, style: label(13, color: kInkSoft, weight: FontWeight.w700)),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < actions.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: GlassButton(
                primary: true,
                onTap: actions[i].$2,
                radius: 16,
                colors: i == 0 ? null : const [Color(0xFF8C7BFF), Color(0xFF6A4CFF)],
                lip: i == 0 ? null : const Color(0xFF4A2FCC),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Text(actions[i].$1, style: display(15)),
              ),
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
    final title = widget.last ? 'Legendary!' : ['Solved!', 'Brilliant!', 'Perfect!'][(widget.stars - 1).clamp(0, 2).toInt()];
    final fade = _iv(0.0, 0.3, Curves.easeOut);
    return AnimatedBuilder(
      animation: _a,
      builder: (_, __) => Container(
        color: Color.fromRGBO(12, 8, 34, 0.55 * fade.value),
        alignment: Alignment.center,
        child: Opacity(
          opacity: fade.value,
          child: Transform.translate(
            offset: Offset(0, 40 * (1 - _iv(0.0, 0.4).value)),
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
              Container(
                margin: const EdgeInsets.fromLTRB(28, 44, 28, 0),
                padding: const EdgeInsets.fromLTRB(22, 66, 22, 22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(34),
                  color: Colors.white,
                  boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 50, offset: Offset(0, 20))],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: display(36, color: kInk, weight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(
                      widget.last
                          ? 'Every vial in every world, sorted.'
                          : 'Solved in ${widget.moves} moves${widget.hard ? '  ·  Hard level' : ''}',
                      style: label(14, color: kInkSoft, weight: FontWeight.w700)),
                  const SizedBox(height: 18),
                  Opacity(
                    opacity: _iv(0.6, 0.85, Curves.easeOut).value,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                      decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(40)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const GemIcon(size: 22),
                        const SizedBox(width: 8),
                        Text('+${widget.reward}', style: display(22, color: const Color(0xFF2F6BFF))),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: GlassButton(
                      primary: true,
                      onTap: widget.onNext,
                      radius: 22,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: Text(widget.last ? 'Home' : 'Next level', style: display(21))),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _LightIcon(icon: Icons.replay_rounded, text: 'Replay', onTap: widget.onReplay),
                    const SizedBox(width: 12),
                    _LightIcon(icon: Icons.home_rounded, text: 'Home', onTap: widget.onHome),
                  ]),
                ]),
              ),
              // stars sit on the card's top edge
              Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: EdgeInsets.only(left: 2, right: 2, bottom: i == 1 ? 18 : 0),
                    child: Transform.scale(
                      scale: _iv(0.25 + i * 0.15, 0.55 + i * 0.15).value.clamp(0.0, 1.4).toDouble(),
                      child: _BigStar(size: i == 1 ? 88 : 68, on: i < widget.stars),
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
        Transform.translate(
          offset: Offset(0, size * 0.05),
          child: Icon(Icons.star_rounded, size: size, color: on ? const Color(0xFFE07A00) : const Color(0xFFCFCBE3)),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: on ? const [Color(0xFFFFE680), kStar, kStarDeep] : const [Color(0xFFF1EFF8), Color(0xFFE2DFEE), Color(0xFFD9D5EA)],
          ).createShader(r),
          child: Icon(Icons.star_rounded, size: size),
        ),
      ]),
    );
  }
}

class _LightIcon extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  const _LightIcon({required this.icon, required this.text, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(color: const Color(0xFFF2F0FA), borderRadius: BorderRadius.circular(18)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: kInk, size: 20),
            const SizedBox(width: 6),
            Text(text, style: display(16, color: kInk)),
          ]),
        ),
      );
}
