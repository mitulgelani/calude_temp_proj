import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A glow sprite rendered once at start-up; every particle, mote and back-light
/// is this one image drawn through a single drawAtlas call per frame.
class GlowSprite {
  static late ui.Image image;
  static const double size = 64;

  static void build() {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    const r = size / 2;
    final paint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFFFFFFF), Color(0x99FFFFFF), Color(0x26FFFFFF), Color(0x00FFFFFF)],
        stops: [0.0, 0.18, 0.5, 1.0],
      ).createShader(const Rect.fromLTWH(0, 0, size, size));
    c.drawCircle(const Offset(r, r), r, paint);
    image = rec.endRecording().toImageSync(size.toInt(), size.toInt());
  }
}

enum PKind { spark, drop, ring, mote, glint }

class Particle {
  Offset p;
  Offset v;
  double life;
  final double maxLife;
  double size;
  final Color color;
  final PKind kind;
  final double grav;
  final double drag;
  Particle(this.p, this.v, this.maxLife, this.size, this.color, this.kind, {this.grav = 0, this.drag = 0}) : life = maxLife;
  double get k => (life / maxLife).clamp(0.0, 1.0).toDouble();
}

/// Additive particle system (sparks, droplets, shock rings, ambient motes).
class Fx {
  final List<Particle> items = [];
  final List<Particle> motes = [];
  final math.Random rnd = math.Random();
  final _transforms = <RSTransform>[];
  final _rects = <Rect>[];
  final _colors = <Color>[];
  static const _src = Rect.fromLTWH(0, 0, GlowSprite.size, GlowSprite.size);
  final Paint _add = Paint()..blendMode = BlendMode.plus;
  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..blendMode = BlendMode.plus;

  void seedMotes(Size area, Color a, Color b) {
    motes.clear();
    for (var i = 0; i < 34; i++) {
      motes.add(Particle(
        Offset(rnd.nextDouble() * area.width, rnd.nextDouble() * area.height),
        Offset((rnd.nextDouble() - 0.5) * 6, -6 - rnd.nextDouble() * 14),
        1e9,
        2 + rnd.nextDouble() * 7,
        Color.lerp(a, b, rnd.nextDouble())!.withValues(alpha: 0.10 + rnd.nextDouble() * 0.22),
        PKind.mote,
      ));
    }
  }

  void burst(Offset at, Color c, {int n = 26, double speed = 220, double size = 9}) {
    for (var i = 0; i < n; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final s = speed * (0.3 + rnd.nextDouble() * 0.9);
      items.add(Particle(at, Offset(math.cos(a) * s, math.sin(a) * s - speed * 0.25), 0.5 + rnd.nextDouble() * 0.6,
          size * (0.5 + rnd.nextDouble()), Color.lerp(c, Colors.white, rnd.nextDouble() * 0.6)!, PKind.spark,
          grav: 260, drag: 2.2));
    }
  }

  void splash(Offset at, Color c, {int n = 3}) {
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + (rnd.nextDouble() - 0.5) * 2.2;
      final s = 60 + rnd.nextDouble() * 120;
      items.add(Particle(at, Offset(math.cos(a) * s, math.sin(a) * s), 0.25 + rnd.nextDouble() * 0.3,
          3 + rnd.nextDouble() * 4, c, PKind.drop,
          grav: 900, drag: 0.5));
    }
  }

  void ring(Offset at, Color c, double radius) {
    items.add(Particle(at, Offset.zero, 0.7, radius, c, PKind.ring));
  }

  void glints(Rect area, Color c, int n) {
    for (var i = 0; i < n; i++) {
      final p = Offset(area.left + rnd.nextDouble() * area.width, area.top + rnd.nextDouble() * area.height);
      items.add(Particle(p, Offset(0, -20 - rnd.nextDouble() * 30), 0.6 + rnd.nextDouble() * 0.8, 5 + rnd.nextDouble() * 8,
          Color.lerp(c, Colors.white, 0.5)!, PKind.glint));
    }
  }

  void update(double dt, Size area) {
    for (final p in items) {
      p.life -= dt;
      p.v = p.v * math.max(0.0, 1 - p.drag * dt) + Offset(0, p.grav * dt);
      p.p += p.v * dt;
    }
    items.removeWhere((p) => p.life <= 0);
    if (items.length > 600) items.removeRange(0, items.length - 600);
    for (final m in motes) {
      m.p += m.v * dt;
      if (m.p.dy < -20) m.p = Offset(rnd.nextDouble() * area.width, area.height + 20);
    }
  }

  void _queue(Offset p, double radius, Color c, [double rot = 0]) {
    final scale = radius * 2 / GlowSprite.size;
    _transforms.add(RSTransform.fromComponents(
        rotation: rot, scale: scale, anchorX: GlowSprite.size / 2, anchorY: GlowSprite.size / 2, translateX: p.dx, translateY: p.dy));
    _rects.add(_src);
    _colors.add(c);
  }

  /// Big soft additive light (back-glows behind vials etc.). Call [flush] after.
  void light(Offset p, double radius, Color c) => _queue(p, radius, c);

  void flush(Canvas canvas) {
    if (_transforms.isEmpty) return;
    canvas.drawAtlas(GlowSprite.image, _transforms, _rects, _colors, BlendMode.modulate, null, _add);
    _transforms.clear();
    _rects.clear();
    _colors.clear();
  }

  void renderMotes(Canvas canvas, double time) {
    for (final m in motes) {
      final tw = 0.6 + 0.4 * math.sin(time * 1.3 + m.size * 3);
      _queue(m.p, m.size * 2.2, m.color.withValues(alpha: m.color.a * tw));
    }
    flush(canvas);
  }

  void render(Canvas canvas) {
    for (final p in items) {
      final k = p.k;
      switch (p.kind) {
        case PKind.spark:
          _queue(p.p, p.size * (0.4 + 0.6 * k) * 2, p.color.withValues(alpha: k));
          break;
        case PKind.drop:
          _queue(p.p, p.size * 1.6, p.color.withValues(alpha: 0.9 * k));
          break;
        case PKind.glint:
          final tw = math.sin(k * math.pi);
          _queue(p.p, p.size * 2 * tw, p.color.withValues(alpha: tw));
          break;
        case PKind.mote:
        case PKind.ring:
          break;
      }
    }
    flush(canvas);
    for (final p in items) {
      if (p.kind != PKind.ring) continue;
      final k = p.k;
      final r = p.size * (1.0 + (1 - k) * 2.2);
      _ring
        ..strokeWidth = 3 + 6 * k
        ..color = p.color.withValues(alpha: 0.55 * k)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      canvas.drawCircle(p.p, r, _ring);
    }
  }
}
