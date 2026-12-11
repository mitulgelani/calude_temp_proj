import 'dart:math' as math;
import 'dart:ui';

/// A vessel design. All values are fractions of the vial box (w x h), mirrored
/// exactly in shaders/vial.frag through the uGeo0 / uGeo1 uniforms.
class VialShape {
  final String name;
  final double margin; // side margin, fraction of w (body width = w - 2*margin*w)
  final double corner; // bottom corner radius, fraction of body radius (1 = round test-tube bottom)
  final double neck; // neck radius / body radius (1 = no neck)
  final double yTop; // mouth height, fraction of h
  final double shoulderTop; // where the neck meets the shoulder, fraction of h
  final double shoulderBot; // where the shoulder meets the body, fraction of h
  final double fillTop; // liquid level of a full vial, fraction of h
  final double base; // glass base thickness, multiple of the wall thickness
  const VialShape(this.name,
      {required this.margin,
      required this.corner,
      required this.neck,
      required this.yTop,
      required this.shoulderTop,
      required this.shoulderBot,
      required this.fillTop,
      required this.base});

  bool get hasNeck => neck < 0.99;
}

/// The vessel collection. Each world uses one, so the look keeps changing as you play.
const List<VialShape> kShapes = [
  // classic lab test tube with a round bottom
  VialShape('Test tube', margin: 0.13, corner: 1.0, neck: 1.0, yTop: 0.10, shoulderTop: 0.10, shoulderBot: 0.10, fillTop: 0.19, base: 1.0),
  // round-shouldered potion bottle with a cork
  VialShape('Potion bottle', margin: 0.07, corner: 0.42, neck: 0.56, yTop: 0.075, shoulderTop: 0.15, shoulderBot: 0.265, fillTop: 0.285, base: 1.9),
  // tall slim column with a short neck
  VialShape('Tall column', margin: 0.15, corner: 0.55, neck: 0.66, yTop: 0.055, shoulderTop: 0.09, shoulderBot: 0.135, fillTop: 0.15, base: 1.7),
  // long-necked apothecary flask
  VialShape('Apothecary flask', margin: 0.05, corner: 0.62, neck: 0.42, yTop: 0.07, shoulderTop: 0.20, shoulderBot: 0.34, fillTop: 0.36, base: 2.1),
];

VialShape shapeForLevel(int level) => kShapes[((level - 1) ~/ 25) % kShapes.length];

/// Geometry of one vial box (w x h).
///
/// The interesting part is [surfaces]: given how much liquid is in each layer and
/// which way is "up" in the vial's local frame, it finds where each level surface
/// sits so that the liquid's area is conserved at any tilt. The shader then just
/// compares dot(p - B, up) against those offsets, which is why the liquid stays
/// level with gravity while the glass rotates during a pour.
class VialGeom {
  final double w, h;
  final VialShape shape;
  late final double m, bw, r, cx, t, yTop, yBot, h4, mouthR;
  late final Offset b; // inner bottom point (origin for the surface offsets)
  late final List<Offset> _poly;
  final Map<int, double> _uprightArea = {};

  VialGeom(this.w, this.h, [this.shape = const VialShape('Test tube', margin: 0.13, corner: 1.0, neck: 1.0, yTop: 0.10, shoulderTop: 0.10, shoulderBot: 0.10, fillTop: 0.19, base: 1.0)]) {
    m = shape.margin * w;
    bw = w - 2 * m;
    r = bw / 2;
    cx = w / 2;
    t = 0.08 * bw;
    yTop = shape.yTop * h;
    yBot = 0.955 * h;
    final tb = t * shape.base;
    b = Offset(cx, yBot - tb);
    h4 = b.dy - shape.fillTop * h;
    mouthR = r * shape.neck;

    // inner outline (left side top->bottom, then right side bottom->top)
    final ri = r - t;
    final rn = math.max(mouthR - t, ri * 0.25);
    final cr = math.max(shape.corner * r - t, 0.5);
    final yb = yBot - tb;
    final sTop = shape.shoulderTop * h, sBot = shape.shoulderBot * h;
    double prof(double y) {
      if (y <= sTop) return rn;
      if (y >= sBot) return ri;
      final k = (y - sTop) / (sBot - sTop);
      return rn + (ri - rn) * (0.5 - 0.5 * math.cos(math.pi * k));
    }

    final left = <Offset>[];
    // top of neck (a bit above the mouth so tilted liquid is never clipped by the polygon)
    left.add(Offset(cx - rn, yTop - h * 0.02));
    if (shape.hasNeck) {
      for (var i = 0; i <= 10; i++) {
        final y = sTop + (sBot - sTop) * i / 10;
        left.add(Offset(cx - prof(y), y));
      }
    }
    // straight side down to the bottom corner, then the corner arc
    final cyc = yb - cr;
    for (var i = 0; i <= 10; i++) {
      final a = math.pi - (math.pi / 2) * i / 10;
      left.add(Offset(cx - (ri - cr) + cr * math.cos(a), cyc + cr * math.sin(a)));
    }
    _poly = [
      ...left,
      for (final p in left.reversed) Offset(2 * cx - p.dx, p.dy),
    ];
  }

  /// Height (px above the inner bottom) of [units] of liquid when upright.
  double heightOf(double units) => units / 4.0 * h4;

  /// Local point of the mouth rim on the pouring side (+1 = right, -1 = left).
  Offset mouthCorner(int side) => Offset(cx + side * mouthR, yTop);

  double _area(Offset up, double d) {
    double f(Offset p) => (p.dx - b.dx) * up.dx + (p.dy - b.dy) * up.dy - d;
    final out = <Offset>[];
    final n = _poly.length;
    for (var i = 0; i < n; i++) {
      final a = _poly[i], c = _poly[(i + 1) % n];
      final fa = f(a), fc = f(c);
      if (fa <= 0) out.add(a);
      if ((fa <= 0) != (fc <= 0)) {
        final k = fa / (fa - fc);
        out.add(Offset(a.dx + (c.dx - a.dx) * k, a.dy + (c.dy - a.dy) * k));
      }
    }
    var s = 0.0;
    for (var i = 0; i < out.length; i++) {
      final a = out[i], c = out[(i + 1) % out.length];
      s += a.dx * c.dy - c.dx * a.dy;
    }
    return s.abs() / 2;
  }

  double _targetArea(double units) {
    final key = (units * 1000).round();
    return _uprightArea[key] ??= _area(const Offset(0, -1), heightOf(units));
  }

  /// Surface offsets for cumulative unit counts [cum] (4 entries), with world-up [up]
  /// expressed in the local frame. Empty -> -1e5 (shader skips the liquid).
  List<double> surfaces(List<double> cum, Offset up) {
    final out = List<double>.filled(4, -1e5);
    final upright = up.dx.abs() < 1e-4 && up.dy < 0;
    double lo0 = 0, hi0 = 0;
    if (!upright) {
      lo0 = double.infinity;
      hi0 = -double.infinity;
      for (final p in _poly) {
        final v = (p.dx - b.dx) * up.dx + (p.dy - b.dy) * up.dy;
        lo0 = math.min(lo0, v);
        hi0 = math.max(hi0, v);
      }
    }
    for (var i = 0; i < 4; i++) {
      final u = cum[i];
      if (u <= 0.0001) continue;
      if (upright) {
        out[i] = heightOf(u);
        continue;
      }
      final target = _targetArea(u);
      var lo = lo0, hi = hi0;
      for (var it = 0; it < 20; it++) {
        final mid = (lo + hi) / 2;
        if (_area(up, mid) < target) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      out[i] = (lo + hi) / 2;
    }
    return out;
  }

  /// Smallest tilt (radians, sign = side) at which [units] of liquid reach the
  /// mouth corner, i.e. the angle where a pour visibly starts to flow.
  double spillAngle(double units, int side) {
    if (units <= 0.0001) return 1.75 * side;
    final corner = mouthCorner(side);
    double lo = 0.2, hi = 2.3;
    for (var it = 0; it < 18; it++) {
      final mid = (lo + hi) / 2;
      final a = mid * side;
      final up = Offset(-math.sin(a), -math.cos(a));
      final d = surfaces([units, units, units, units], up)[3];
      final sc = (corner.dx - b.dx) * up.dx + (corner.dy - b.dy) * up.dy;
      if (d >= sc) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    return hi * side;
  }

  /// Uniform values for the shader (uGeo0, uGeo1).
  List<double> get uniforms => [shape.margin, shape.corner, shape.neck, shape.yTop, shape.shoulderTop, shape.shoulderBot, shape.fillTop, shape.base];
}
