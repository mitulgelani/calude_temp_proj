import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart' show FlameGame, Vector2;
import 'package:flutter/material.dart';

import '../core/audio.dart';
import '../core/levels.dart';
import '../core/palette.dart';
import '../core/progress.dart';
import 'fx.dart';
import 'puzzle.dart';
import 'vial_geom.dart';

/// Compiled GPU programs, loaded once in main().
class Shaders {
  static late ui.FragmentProgram vial;
  static late ui.FragmentProgram background;
  static Future<void> load() async {
    vial = await ui.FragmentProgram.fromAsset('shaders/vial.frag');
    background = await ui.FragmentProgram.fromAsset('shaders/background.frag');
  }
}

/// Display copy of one liquid run (animated amounts, unlike the integer logic).
class Seg {
  int color;
  double amount;
  bool hidden;
  Seg(this.color, this.amount, this.hidden);
}

class VialView {
  final int index;
  Offset home = Offset.zero; // resting top-left
  Offset pos = Offset.zero; // current top-left
  Offset _prevPos = Offset.zero;
  Offset _prevVel = Offset.zero;
  double angle = 0;
  double lift = 0, liftVel = 0;
  bool selected = false;
  double sel = 0;
  double seal = 0;
  bool sealed = false;
  double slosh = 0, sloshVel = 0;
  double fizz = 0;
  double shake = 0;
  double intro = 0; // < 0 waiting, 0..1 dropping in
  double winHop = 0;
  bool busy = false;
  final double seed;
  List<Seg> segs = [];
  late final ui.FragmentShader shader = Shaders.vial.fragmentShader();
  late final ui.FragmentShader reflShader = Shaders.vial.fragmentShader();

  VialView(this.index) : seed = (index * 0.618034) % 1.0;

  double get units => segs.fold(0.0, (a, s) => a + s.amount);
}

class _Pour {
  final int from, to, color, count, side;
  final MoveResult result;
  final Offset start;
  final double ang0, ang1;
  double t = 0;
  double poured = 0;
  bool streamOn = false;
  double streamHead = 0, streamTail = 0; // 0..1 along the fall
  static const double tMove = 0.30, tBack = 0.30;
  final double tPour;
  _Pour(this.from, this.to, this.color, this.count, this.side, this.result, this.start, this.ang0, this.ang1)
      : tPour = 0.20 + 0.11 * count;
  double get total => tMove + tPour + tBack;
}

double _easeInOut(double x) => x < 0.5 ? 4.0 * x * x * x : 1.0 - math.pow(-2.0 * x + 2.0, 3).toDouble() / 2.0;
double _easeOutBack(double x) {
  const c1 = 1.70158, c3 = c1 + 1;
  return 1.0 + c3 * math.pow(x - 1.0, 3).toDouble() + c1 * math.pow(x - 1.0, 2).toDouble();
}

typedef WinCallback = void Function(int stars, int moves);

/// The board: layout, input, pour choreography, rendering. Built on Flame's game
/// loop; all drawing is custom (two fragment shaders + one particle atlas).
class LumoraGame extends FlameGame {
  final LevelDef level;
  final WinCallback onWin;
  final VoidCallback onChanged;
  final VoidCallback onStuck;

  late Puzzle puzzle;
  final List<VialView> views = [];
  final List<_Pour> pours = [];
  final Fx fx = Fx();
  late Chapter chapter;
  late final ui.FragmentShader _bg = Shaders.background.fragmentShader();

  double time = 0;
  double topInset = 120, bottomInset = 130;
  double vw = 60, vh = 200;
  late VialGeom geom;
  List<double> rowShelf = [];
  int? selectedIdx;
  List<int>? hintMove;
  double hintT = 0;
  bool usedHint = false;
  bool usedExtra = false;
  bool won = false;
  double winT = -1;
  double pulse = 0;
  double _slowFrames = 0;
  bool lowQuality = false;
  bool _stuckReported = false;

  LumoraGame({required this.level, required this.onWin, required this.onChanged, required this.onStuck}) {
    chapter = chapterFor(level.number);
    lowQuality = !Progress.instance.highQuality;
    _setup();
  }

  @override
  Color backgroundColor() => const Color(0xFF05040C);

  void _setup() {
    puzzle = Puzzle.fromStrings(level.vials);
    views
      ..clear()
      ..addAll(List.generate(puzzle.length, (i) => VialView(i)));
    pours.clear();
    selectedIdx = null;
    hintMove = null;
    won = false;
    winT = -1;
    _stuckReported = false;
    for (final v in views) {
      _syncFromLogic(v);
      v.intro = -0.05 * v.index;
    }
  }

  void restart() {
    if (won) return;
    usedHint = false;
    _setup();
    if (usedExtra) {
      // a purchased vial survives a restart
      puzzle.addEmptyVial();
      views.add(VialView(views.length)..intro = -0.05 * views.length);
    }
    _layout(snap: true);
    onChanged();
  }

  // ------------------------------------------------------------------ layout
  void setInsets(double top, double bottom) {
    topInset = top;
    bottomInset = bottom;
    if (size.x > 0) _layout(snap: false);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _layout(snap: true);
    fx.seedMotes(Size(size.x, size.y), chapter.accentColor, chapter.accent2Color);
  }

  void _layout({required bool snap}) {
    final n = views.length;
    final w = size.x, h = size.y;
    if (w <= 0 || h <= 0) return;
    final availW = math.min(w - 16, 560.0);
    final availH = h - topInset - bottomInset;
    var best = 0.0;
    var bestRows = 1;
    for (var rows = 1; rows <= 3; rows++) {
      final per = (n / rows).ceil();
      final byW = availW / per;
      const rowGap = 0.26; // extra space per row for shadow + lift, in vial heights
      final byH = availH / (rows * (3.3 * (1 + rowGap)));
      final cand = math.min(math.min(byW, byH), 98.0);
      if (cand > best + 0.5) {
        best = cand;
        bestRows = rows;
      }
    }
    vw = best;
    vh = vw * 3.3;
    geom = VialGeom(vw, vh, shapeForLevel(level.number));
    final per = (n / bestRows).ceil();
    final rowH = vh * 1.26;
    final blockH = rowH * bestRows - vh * 0.26;
    final top0 = topInset + (availH - blockH) / 2 + vh * 0.06;
    rowShelf = [];
    for (var r = 0; r < bestRows; r++) {
      rowShelf.add(top0 + r * rowH + geom.yBot);
    }
    for (var i = 0; i < n; i++) {
      final r = i ~/ per;
      final c = i % per;
      final cnt = math.min(per, n - r * per);
      final x = w / 2 - cnt * vw / 2 + c * vw;
      final y = top0 + r * rowH;
      views[i].home = Offset(x, y);
      if (snap || views[i].pos == Offset.zero) {
        views[i].pos = views[i].intro < 1 ? views[i].home - Offset(0, h * 0.55) : views[i].home;
        views[i]._prevPos = views[i].pos;
      }
    }
  }

  int _rowOf(int i) {
    final per = (views.length / rowShelf.length).ceil();
    return (i ~/ per).clamp(0, rowShelf.length - 1).toInt();
  }

  // ------------------------------------------------------------------ logic -> display
  void _syncFromLogic(VialView v) {
    final units = puzzle.vials[v.index];
    final segs = <Seg>[];
    for (final u in units) {
      if (segs.isNotEmpty && segs.last.color == u.color && !segs.last.hidden && !u.hidden) {
        segs.last.amount += 1;
      } else {
        segs.add(Seg(u.color, 1, u.hidden));
      }
    }
    v.segs = segs;
    final s = puzzle.isSealed(v.index);
    v.sealed = s;
    if (!s) v.seal = 0;
  }

  // ------------------------------------------------------------------ input
  int? _hit(Offset p) {
    for (final v in views) {
      final r = Rect.fromLTWH(v.home.dx, v.home.dy - vh * 0.12, vw, vh * 1.16);
      if (r.contains(p)) return v.index;
    }
    return null;
  }

  void tap(Offset p) {
    Audio.unlock();
    if (won) return;
    final i = _hit(p);
    if (i == null) {
      _deselect();
      return;
    }
    final v = views[i];
    if (selectedIdx == null) {
      if (v.busy || puzzle.isEmpty(i) || puzzle.isSealed(i)) {
        if (!v.busy) {
          v.shake = 0.35;
          Audio.invalid();
        }
        return;
      }
      _select(i);
      return;
    }
    final from = selectedIdx!;
    if (from == i) {
      _deselect();
      return;
    }
    if (v.busy || views[from].busy) return;
    if (puzzle.canPour(from, i)) {
      _startPour(from, i);
    } else if (!puzzle.isEmpty(i) && !puzzle.isSealed(i)) {
      _select(i); // switch selection
    } else {
      views[from].shake = 0.35;
      Audio.invalid();
      _deselect();
    }
  }

  void _select(int i) {
    if (selectedIdx != null) views[selectedIdx!].selected = false;
    selectedIdx = i;
    views[i].selected = true;
    Audio.select(puzzle.topColor(i) ?? 0);
  }

  void _deselect() {
    if (selectedIdx != null) views[selectedIdx!].selected = false;
    selectedIdx = null;
  }

  // ------------------------------------------------------------------ actions
  void _startPour(int from, int to) {
    final src = views[from], dst = views[to];
    final before = puzzle.vials[from].length;
    final result = puzzle.pour(from, to);
    if (hintMove != null) hintMove = null;
    src.selected = false;
    selectedIdx = null;
    src.busy = true;
    dst.busy = true;
    final side = src.home.dx <= dst.home.dx ? 1 : -1;
    final after = before - result.count;
    // tilt until the liquid actually reaches the lip, then keep tipping as it drains
    final a0 = math.min(geom.spillAngle(before.toDouble(), 1) + 0.06, 1.62);
    final drain = math.min(geom.spillAngle(0.08, 1) + 0.12, 2.1);
    final a1 = after == 0 ? math.max(a0 + 0.25, math.max(1.75, drain)) : math.min(math.max(geom.spillAngle(after.toDouble(), 1) + 0.10, a0 + 0.12), 2.0);
    pours.add(_Pour(from, to, result.color, result.count, side, result, src.pos, a0 * side, a1 * side));
    onChanged();
  }

  bool get canUndo => puzzle.canUndo && pours.isEmpty && !won;

  void undo() {
    if (!canUndo) return;
    puzzle.undo();
    for (final v in views) {
      _syncFromLogic(v);
      v.seal = v.sealed ? 1 : 0;
    }
    _deselect();
    hintMove = null;
    Audio.click();
    onChanged();
  }

  void addVial() {
    if (usedExtra || won) return;
    usedExtra = true;
    puzzle.addEmptyVial();
    final v = VialView(views.length);
    views.add(v);
    _layout(snap: false);
    v.pos = v.home - Offset(0, size.y * 0.5);
    v.intro = 0;
    _stuckReported = false;
    onChanged();
  }

  bool showHint() {
    if (won || pours.isNotEmpty) return false;
    final m = puzzle.hint();
    if (m == null) return false;
    usedHint = true;
    hintMove = m;
    hintT = 0;
    _deselect();
    return true;
  }

  /// Free, auto-repeating guidance for the first level.
  void tutorialHint() {
    if (won || pours.isNotEmpty) return;
    hintMove = puzzle.hint();
    hintT = 0;
  }

  int get moves => puzzle.moves;
  bool get idle => pours.isEmpty;

  int starsFor(int moves) {
    final par = level.par + level.hiddenCount ~/ 2;
    var s = 1;
    if (moves <= (par * 1.5).ceil() + 4) s = 2;
    if (moves <= (par * 1.12).ceil() + 2) s = 3;
    if (usedHint && s > 2) s = 2;
    return s;
  }

  // ------------------------------------------------------------------ update
  @override
  void update(double dt) {
    super.update(dt);
    dt = dt.clamp(0.0, 0.05).toDouble();
    time += dt;
    hintT += dt;
    pulse = math.max(0.0, pulse - dt * 1.2);

    // adaptive quality: if we keep missing frames, drop the expensive backdrop layers
    if (dt > 1 / 40) {
      _slowFrames += dt;
    } else {
      _slowFrames = math.max(0.0, _slowFrames - dt * 0.5);
    }
    if (_slowFrames > 2.5) lowQuality = true;

    for (final p in pours.toList()) {
      _updatePour(p, dt);
    }

    for (final v in views) {
      // intro drop-in
      if (v.intro < 1) {
        v.intro = math.min(1.0, v.intro + dt * 2.2);
      }
      // selection lift spring
      final target = v.selected ? 1.0 : 0.0;
      final acc = (target - v.lift) * 340 - v.liftVel * 30;
      v.liftVel += acc * dt;
      v.lift += v.liftVel * dt;
      v.sel += ((v.selected ? 1.0 : 0.0) - v.sel) * math.min(1.0, dt * 12);
      if (v.shake > 0) v.shake = math.max(0.0, v.shake - dt);
      v.fizz = math.max(0.0, v.fizz - dt * 0.7);
      if (v.sealed && v.seal < 1) v.seal = math.min(1.0, v.seal + dt * 2.4);
      if (v.winHop > 0) v.winHop = math.max(0.0, v.winHop - dt * 1.6);

      if (!v.busy) {
        final ik = v.intro <= 0 ? 0.0 : _easeOutBack(v.intro.clamp(0.0, 1.0).toDouble());
        final drop = (1 - ik) * (size.y * 0.55);
        final shakeX = v.shake > 0 ? math.sin(v.shake * 60) * 7 * (v.shake / 0.35) : 0.0;
        final hop = v.winHop > 0 && v.winHop <= 1 ? math.sin(v.winHop * math.pi) * vh * 0.10 : 0.0;
        final goal = v.home + Offset(shakeX, -v.lift * vh * 0.09 - drop - hop);
        v.pos = Offset.lerp(v.pos, goal, math.min(1.0, dt * 22))!;
        v.angle += (0 - v.angle) * math.min(1.0, dt * 14);
      }

      // liquid slosh from the glass' own acceleration
      final vel = (v.pos - v._prevPos) / math.max(dt, 1e-4);
      final accel = (vel - v._prevVel) / math.max(dt, 1e-4);
      v._prevPos = v.pos;
      v._prevVel = vel;
      final force = (accel.dx / 9000).clamp(-0.6, 0.6).toDouble();
      v.sloshVel += (-v.slosh * 120 - v.sloshVel * 6.5 - force * 40) * dt;
      v.slosh = (v.slosh + v.sloshVel * dt).clamp(-0.5, 0.5).toDouble();
    }

    fx.update(dt, Size(size.x, size.y));

    if (!won && pours.isEmpty && puzzle.isSolved) {
      won = true;
      winT = 0;
    }
    if (won) {
      final prev = winT;
      winT += dt;
      if (prev < 0.35 && winT >= 0.35) {
        Audio.win();
        pulse = 1;
        for (var k = 0; k < views.length; k++) {
          final v = views[k];
          v.winHop = 1.0 + k * 0.08;
          if (v.segs.isNotEmpty) {
            fx.burst(v.pos + Offset(vw / 2, vh * 0.3), kLiquids[v.segs.first.color].color, n: 18, speed: 260);
          }
        }
        fx.glints(Rect.fromLTWH(0, topInset, size.x, size.y - topInset - bottomInset), const Color(0xFFFFFFFF), 50);
      }
      if (prev < 1.5 && winT >= 1.5) {
        onWin(starsFor(puzzle.moves), puzzle.moves);
      }
    } else if (pours.isEmpty && !_stuckReported && puzzle.isStuck) {
      _stuckReported = true;
      onStuck();
    }
  }

  Offset _rot(Offset p, double a) {
    final c = math.cos(a), s = math.sin(a);
    return Offset(p.dx * c - p.dy * s, p.dx * s + p.dy * c);
  }

  /// Top-left position that puts [v]'s mouth corner at world point [m] for angle [a].
  Offset _pourPos(Offset m, double a, int side) {
    final center = Offset(vw / 2, vh / 2);
    final corner = geom.mouthCorner(side);
    final c = m - _rot(corner - center, a);
    return c - center;
  }

  void _updatePour(_Pour p, double dt) {
    final src = views[p.from], dst = views[p.to];
    p.t += dt;
    final mouth = Offset(dst.home.dx + vw / 2 - p.side * geom.mouthR * 0.18, dst.home.dy + geom.yTop - vh * 0.16);
    if (p.t < _Pour.tMove) {
      final k = _easeInOut(p.t / _Pour.tMove);
      final ang = p.ang0 * k;
      final goal = _pourPos(mouth, ang, p.side);
      src.pos = Offset.lerp(p.start, goal, k)!;
      src.angle = ang;
    } else if (p.t < _Pour.tMove + p.tPour) {
      final k = (p.t - _Pour.tMove) / p.tPour;
      final ang = p.ang0 + (p.ang1 - p.ang0) * _easeInOut(k);
      src.angle = ang;
      src.pos = _pourPos(mouth, ang, p.side);
      if (!p.streamOn) {
        p.streamOn = true;
        Audio.pour();
      }
      p.streamHead = math.min(1.0, p.streamHead + dt / 0.07);
      final ease = k < 0.12 ? 0.0 : ((k - 0.12) / 0.88).clamp(0.0, 1.0).toDouble();
      final want = p.count * ease;
      final d = want - p.poured;
      if (d > 0) {
        _transfer(src, dst, p.color, d);
        p.poured = want;
      }
      dst.fizz = 1;
      if (fx.rnd.nextDouble() < 0.6) {
        fx.splash(Offset(mouth.dx, _surfaceY(dst)), kLiquids[p.color].color);
      }
    } else {
      if (p.poured < p.count) {
        _transfer(src, dst, p.color, p.count - p.poured);
        p.poured = p.count.toDouble();
      }
      p.streamTail = math.min(1.0, p.streamTail + dt / 0.08);
      final k = ((p.t - _Pour.tMove - p.tPour) / _Pour.tBack).clamp(0.0, 1.0).toDouble();
      final e = _easeInOut(k);
      final from = _pourPos(mouth, p.ang1, p.side);
      src.pos = Offset.lerp(from, src.home, e)!;
      src.angle = p.ang1 * (1 - e);
      if (k >= 1) {
        src.angle = 0;
        src.pos = src.home;
        src.busy = false;
        dst.busy = false;
        pours.remove(p);
        _finishPour(p);
      }
    }
  }

  double _surfaceY(VialView v) => v.pos.dy + geom.b.dy - geom.heightOf(v.units);

  void _transfer(VialView src, VialView dst, int color, double amt) {
    var left = amt;
    while (left > 1e-6 && src.segs.isNotEmpty) {
      final top = src.segs.last;
      final take = math.min(left, top.amount);
      top.amount -= take;
      left -= take;
      if (top.amount <= 1e-6) src.segs.removeLast();
    }
    if (dst.segs.isNotEmpty && dst.segs.last.color == color && !dst.segs.last.hidden) {
      dst.segs.last.amount += amt;
    } else {
      dst.segs.add(Seg(color, amt, false));
    }
  }

  void _finishPour(_Pour p) {
    final src = views[p.from], dst = views[p.to];
    _syncFromLogic(src);
    final wasSealed = dst.seal > 0;
    _syncFromLogic(dst);
    if (p.result.completedTarget && !wasSealed) {
      dst.seal = 0.001;
      Audio.seal(p.color);
      final c = kLiquids[p.color].color;
      final top = dst.pos + Offset(vw / 2, geom.yTop);
      fx.burst(top, c, n: 34, speed: 240, size: 10);
      fx.ring(top, c, vw * 0.5);
      fx.glints(Rect.fromLTWH(dst.pos.dx, dst.pos.dy + geom.yTop, vw, vh * 0.8), c, 10);
    }
    for (final i in p.result.revealed) {
      final v = views[i];
      _syncFromLogic(v);
      Audio.reveal();
      final y = v.pos.dy + geom.b.dy - geom.heightOf(v.units - 0.5);
      fx.burst(Offset(v.pos.dx + vw / 2, y), kLiquids[puzzle.topColor(i) ?? 0].color, n: 16, speed: 120, size: 7);
    }
    onChanged();
  }

  // ------------------------------------------------------------------ render
  @override
  void render(Canvas canvas) {
    final w = size.x, h = size.y;
    // 1) backdrop shader
    final bg = _bg;
    bg
      ..setFloat(0, w)
      ..setFloat(1, h)
      ..setFloat(2, time)
      ..setFloat(3, chapter.top[0])
      ..setFloat(4, chapter.top[1])
      ..setFloat(5, chapter.top[2])
      ..setFloat(6, chapter.bottom[0])
      ..setFloat(7, chapter.bottom[1])
      ..setFloat(8, chapter.bottom[2])
      ..setFloat(9, chapter.accent[0])
      ..setFloat(10, chapter.accent[1])
      ..setFloat(11, chapter.accent[2])
      ..setFloat(12, chapter.accent2[0])
      ..setFloat(13, chapter.accent2[1])
      ..setFloat(14, chapter.accent2[2])
      ..setFloat(15, lowQuality ? 0.0 : 1.0)
      ..setFloat(16, pulse);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..shader = bg);

    // 2) soft colour bloom behind finished / selected vials
    for (final v in views) {
      if (v.segs.isEmpty) continue;
      final a = 0.16 * v.sel + 0.20 * v.seal;
      if (a < 0.01) continue;
      final c = kLiquids[v.segs.last.color].color;
      fx.light(v.pos + Offset(vw / 2, vh * 0.58), vw * (1.1 + 0.3 * v.seal), c.withValues(alpha: a));
    }
    fx.flush(canvas);

    // 3) contact shadows: a soft dark ellipse under each vial that shrinks as it lifts
    for (final v in views) {
      if (v.angle.abs() > 0.01) continue;
      final floorY = rowShelf[_rowOf(v.index)] + vh * 0.012;
      final lift = (floorY - (v.pos.dy + geom.yBot)).clamp(0.0, vh).toDouble();
      final k = (1.0 - lift / (vh * 0.35)).clamp(0.25, 1.0).toDouble() * (v.intro < 0 ? 0.0 : math.min(1.0, v.intro * 3));
      final r = Rect.fromCenter(center: Offset(v.pos.dx + vw / 2, floorY), width: vw * 0.95 * (0.6 + 0.4 * k), height: vw * 0.22 * (0.6 + 0.4 * k));
      _shadowPaint.color = Color.fromRGBO(8, 4, 28, 0.34 * k);
      canvas.drawOval(r, _shadowPaint);
    }

    // 5) vials (pouring ones last so they pass in front)
    for (final v in views) {
      if (v.angle.abs() > 0.001) continue;
      canvas.save();
      canvas.translate(v.pos.dx, v.pos.dy);
      _drawVial(canvas, v);
      _drawOverlays(canvas, v);
      canvas.restore();
    }
    for (final v in views) {
      if (v.angle.abs() <= 0.001) continue;
      canvas.save();
      canvas.translate(v.pos.dx + vw / 2, v.pos.dy + vh / 2);
      canvas.rotate(v.angle);
      canvas.translate(-vw / 2, -vh / 2);
      _drawVial(canvas, v);
      canvas.restore();
    }

    // 6) pour streams
    for (final p in pours) {
      _drawStream(canvas, p);
    }

    // 7) hint guide
    if (hintMove != null) _drawHint(canvas);

    // 8) particles
    fx.render(canvas);
    super.render(canvas);
  }

  final Paint _shadowPaint = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

  void _drawVial(Canvas canvas, VialView v, {bool reflect = false}) {
    final s = reflect ? v.reflShader : v.shader;
    final up = Offset(-math.sin(v.angle), -math.cos(v.angle));
    final cum = <double>[0, 0, 0, 0];
    var acc = 0.0;
    for (var i = 0; i < 4; i++) {
      if (i < v.segs.length) acc += v.segs[i].amount;
      cum[i] = acc;
    }
    final d = geom.surfaces(cum, up);
    s
      ..setFloat(0, vw)
      ..setFloat(1, vh)
      ..setFloat(2, time)
      ..setFloat(3, up.dx)
      ..setFloat(4, up.dy)
      ..setFloat(5, d[0])
      ..setFloat(6, d[1])
      ..setFloat(7, d[2])
      ..setFloat(8, d[3]);
    for (var i = 0; i < 4; i++) {
      final seg = v.segs.isEmpty ? null : v.segs[math.min(i, v.segs.length - 1)];
      final liq = kLiquids[(seg?.color ?? 0) % kLiquids.length];
      s
        ..setFloat(9 + i * 3, liq.r)
        ..setFloat(10 + i * 3, liq.g)
        ..setFloat(11 + i * 3, liq.b);
      final hid = (seg != null && i < v.segs.length && seg.hidden) ? 1.0 : 0.0;
      s.setFloat(21 + i, hid);
    }
    s
      ..setFloat(25, reflect ? 0.0 : v.sel)
      ..setFloat(26, v.seal)
      ..setFloat(27, v.slosh)
      ..setFloat(28, v.fizz)
      ..setFloat(29, v.intro < 0 ? 0.0 : math.min(1.0, v.intro * 3))
      ..setFloat(30, reflect ? 1.0 : 0.0)
      ..setFloat(31, v.seed);
    final gu = geom.uniforms;
    for (var i = 0; i < 8; i++) {
      s.setFloat(32 + i, gu[i]);
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, vw, vh), Paint()..shader = s);
  }

  static final Map<String, TextPainter> _glyphs = {};
  TextPainter _glyph(String g, double size, Color c) {
    final key = '$g|${size.round()}|${c.toARGB32()}';
    return _glyphs.putIfAbsent(key, () {
      final tp = TextPainter(
        text: TextSpan(
          text: g,
          style: TextStyle(
            fontSize: size,
            color: c,
            fontWeight: FontWeight.w800,
            shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 4)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      return tp;
    });
  }

  /// "?" on mystery layers and optional colour-blind glyphs (upright vials only).
  void _drawOverlays(Canvas canvas, VialView v) {
    var base = 0.0;
    final symbols = Progress.instance.symbols;
    for (final s in v.segs) {
      if (s.hidden || symbols) {
        for (var u = 0; u < s.amount.round(); u++) {
          final yMid = geom.b.dy - geom.heightOf(base + u + 0.5);
          final tp = s.hidden
              ? _glyph('?', vw * 0.32, const Color(0xF2FFFFFF))
              : _glyph(kLiquids[s.color].symbol, vw * 0.24, const Color(0xE6FFFFFF));
          tp.paint(canvas, Offset(vw / 2 - tp.width / 2, yMid - tp.height / 2));
        }
      }
      base += s.amount;
    }
  }

  void _drawStream(Canvas canvas, _Pour p) {
    if (!p.streamOn) return;
    final src = views[p.from], dst = views[p.to];
    final center = Offset(vw / 2, vh / 2);
    final corner = geom.mouthCorner(p.side) + Offset(p.side * 1.5, 2);
    final start = src.pos + center + _rot(corner - center, src.angle);
    final endY = _surfaceY(dst);
    final fall = endY - start.dy;
    if (fall <= 2) return;
    final y0 = start.dy + fall * p.streamTail;
    final y1 = start.dy + fall * p.streamHead;
    if (y1 - y0 < 1) return;
    final c = kLiquids[p.color].color;
    final wob = math.sin(time * 40) * 0.6;
    final path = Path()
      ..moveTo(start.dx, y0)
      ..quadraticBezierTo(start.dx + p.side * 2 + wob, (y0 + y1) / 2, start.dx + wob * 0.5, y1);
    final width = vw * 0.085;
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width * 2.6
          ..color = c.withValues(alpha: 0.35)
          ..blendMode = BlendMode.plus
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width
          ..shader = LinearGradient(
            colors: [Color.lerp(c, Colors.white, 0.25)!, c, Color.lerp(c, Colors.black, 0.15)!],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(Rect.fromLTWH(start.dx - width, y0, width * 2, y1 - y0)));
    canvas.drawLine(
        Offset(start.dx - width * 0.22, y0 + 2),
        Offset(start.dx - width * 0.22 + wob * 0.5, y1 - 2),
        Paint()
          ..strokeWidth = width * 0.22
          ..strokeCap = StrokeCap.round
          ..color = const Color(0x8CFFFFFF));
    // impact glow
    if (p.streamHead >= 1 && p.streamTail < 1) {
      fx.light(Offset(start.dx, endY), vw * 0.45, c.withValues(alpha: 0.55));
      fx.flush(canvas);
    }
  }

  void _drawHint(Canvas canvas) {
    final m = hintMove!;
    final a = views[m[0]], b = views[m[1]];
    final k = 0.5 + 0.5 * math.sin(hintT * 6);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.45 + 0.5 * k)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
    for (final v in [a, b]) {
      final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(v.pos.dx + vw * 0.06, v.pos.dy + vh * 0.04, vw * 0.88, vh * 0.96), Radius.circular(vw * 0.44));
      canvas.drawRRect(r, paint);
    }
    // arc arrow from a to b
    final p0 = a.pos + Offset(vw / 2, vh * 0.02);
    final p1 = b.pos + Offset(vw / 2, vh * 0.02);
    final mid = Offset((p0.dx + p1.dx) / 2, math.min(p0.dy, p1.dy) - vh * 0.28);
    final path = Path()
      ..moveTo(p0.dx, p0.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, p1.dx, p1.dy - 8);
    final ap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.5 + 0.5 * k);
    canvas.drawPath(path, ap);
    final dir = (p1 - Offset(0, 8)) - mid;
    final ang = math.atan2(dir.dy, dir.dx);
    final tip = p1 - const Offset(0, 8);
    final head = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - 12 * math.cos(ang - 0.5), tip.dy - 12 * math.sin(ang - 0.5))
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - 12 * math.cos(ang + 0.5), tip.dy - 12 * math.sin(ang + 0.5));
    canvas.drawPath(head, ap);

    // tutorial hand: taps the source, then the target
    final cyc = (hintT % 1.8) / 1.8;
    final onB = cyc >= 0.5;
    final local = (cyc % 0.5) / 0.5;
    final press = local < 0.35 ? 0.0 : (local < 0.55 ? (local - 0.35) / 0.2 : 1.0 - (local - 0.55) / 0.45);
    final v = onB ? b : a;
    final handAt = v.pos + Offset(vw * 0.52, vh * 0.56 + 6 * press);
    _drawHand(canvas, handAt, vw * 0.95, 1 - 0.08 * press);
  }

  /// White cartoon glove pointing up; [tip] is the fingertip.
  void _drawHand(Canvas canvas, Offset tip, double size, double scale) {
    final u = size;
    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(-0.28);
    canvas.scale(scale);
    final finger = RRect.fromLTRBR(-0.10 * u, 0, 0.10 * u, 0.52 * u, Radius.circular(0.10 * u));
    final palm = RRect.fromLTRBR(-0.14 * u, 0.30 * u, 0.36 * u, 0.80 * u, Radius.circular(0.16 * u));
    final thumb = RRect.fromLTRBR(-0.30 * u, 0.42 * u, -0.02 * u, 0.62 * u, Radius.circular(0.10 * u));
    final k1 = RRect.fromLTRBR(0.06 * u, 0.26 * u, 0.22 * u, 0.48 * u, Radius.circular(0.08 * u));
    final k2 = RRect.fromLTRBR(0.20 * u, 0.30 * u, 0.36 * u, 0.52 * u, Radius.circular(0.08 * u));
    final cuff = RRect.fromLTRBR(-0.10 * u, 0.76 * u, 0.34 * u, 0.92 * u, Radius.circular(0.05 * u));
    final parts = [cuff, palm, thumb, k2, k1, finger];
    // tap ripple at the fingertip
    canvas.drawCircle(Offset.zero, 0.14 * u * (1.8 - scale * 0.8), Paint()..color = const Color(0x40FFFFFF));
    final out = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.5, u * 0.045)
      ..color = const Color(0xFF1B0F52);
    final shadow = Paint()..color = const Color(0x55000000);
    for (final r in parts) {
      canvas.drawRRect(r.shift(Offset(0.03 * u, 0.05 * u)), shadow);
    }
    for (final r in parts) {
      canvas.drawRRect(r, out);
    }
    for (final r in parts) {
      canvas.drawRRect(
          r,
          Paint()
            ..shader = const LinearGradient(colors: [Colors.white, Color(0xFFDDE0F0)], stops: [0.55, 1.0]).createShader(r.outerRect));
    }
    // finger crease lines
    final crease = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, u * 0.022)
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x661B0F52);
    canvas.drawLine(Offset(0.13 * u, 0.40 * u), Offset(0.13 * u, 0.50 * u), crease);
    canvas.drawLine(Offset(0.27 * u, 0.44 * u), Offset(0.27 * u, 0.54 * u), crease);
    // gloss on the finger
    canvas.drawRRect(RRect.fromLTRBR(-0.06 * u, 0.05 * u, -0.01 * u, 0.30 * u, Radius.circular(0.03 * u)), Paint()..color = const Color(0xCCFFFFFF));
    canvas.restore();
  }
}
