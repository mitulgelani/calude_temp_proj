import 'dart:math' as math;
import 'dart:ui';

/// Geometry of one vial box (w x h), mirrored exactly in shaders/vial.frag.
///
/// The interesting part is [surfaces]: given how much liquid is in each layer and
/// which way is "up" in the vial's local frame, it finds where each level surface
/// sits so that the liquid's area is conserved at any tilt. The shader then just
/// compares dot(p - B, up) against those offsets, which is why the liquid stays
/// level with gravity while the glass rotates during a pour.
class VialGeom {
  final double w, h;
  late final double m, bw, r, cx, t, yTop, yBot, h4;
  late final Offset b; // inner bottom point (origin for the surface offsets)
  late final List<Offset> _poly;
  final Map<int, double> _uprightArea = {};

  VialGeom(this.w, this.h) {
    m = 0.13 * w;
    bw = w - 2 * m;
    r = bw / 2;
    cx = w / 2;
    t = 0.08 * bw;
    yTop = 0.10 * h;
    yBot = 0.955 * h;
    h4 = (yBot - t) - (yTop + 0.09 * h);
    b = Offset(cx, yBot - t);
    final ri = r - t;
    final cyc = yBot - r;
    _poly = <Offset>[];
    for (var i = 0; i <= 16; i++) {
      final a = math.pi * i / 16;
      _poly.add(Offset(cx + ri * math.cos(a), cyc + ri * math.sin(a)));
    }
    _poly
      ..add(Offset(cx - ri, yTop))
      ..add(Offset(cx + ri, yTop));
  }

  /// Height (px above the inner bottom) of [units] of liquid when upright.
  double heightOf(double units) => units / 4.0 * h4;

  /// Local point of the mouth rim on the pouring side (+1 = right, -1 = left).
  Offset mouthCorner(int side) => Offset(cx + side * r, yTop);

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
    double lo = 0.2, hi = 1.9;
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
}
