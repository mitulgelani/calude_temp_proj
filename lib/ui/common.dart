import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/audio.dart';
import '../core/palette.dart';
import '../core/progress.dart';
import '../game/lumora_game.dart';

const kGold = Color(0xFFFFE3A3);
const kGoldDeep = Color(0xFFE0A84E);
const kInk = Color(0xFF07060F);
const kText = Color(0xFFF4F1FF);
const kTextDim = Color(0xA6D9D3F5);

TextStyle display(double size, {Color color = kText, double spacing = 6, FontWeight weight = FontWeight.w300}) =>
    TextStyle(fontSize: size, color: color, letterSpacing: spacing, fontWeight: weight, height: 1.0);

TextStyle label(double size, {Color color = kText, double spacing = 1.6, FontWeight weight = FontWeight.w600}) =>
    TextStyle(fontSize: size, color: color, letterSpacing: spacing, fontWeight: weight);

/// Live shader backdrop for menus (same program as the game board).
class ShaderBackdrop extends StatefulWidget {
  final Chapter chapter;
  final Widget? child;
  const ShaderBackdrop({super.key, required this.chapter, this.child});
  @override
  State<ShaderBackdrop> createState() => _ShaderBackdropState();
}

class _ShaderBackdropState extends State<ShaderBackdrop> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);
  late final ui.FragmentShader _shader = Shaders.background.fragmentShader();

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(child: CustomPaint(painter: _BackdropPainter(_shader, widget.chapter, _time))),
      if (widget.child != null) widget.child!,
    ]);
  }
}

class _BackdropPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final Chapter c;
  final ValueNotifier<double> time;
  _BackdropPainter(this.shader, this.c, this.time) : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    final v = [
      size.width, size.height, time.value + 20, //
      ...c.top, ...c.bottom, ...c.accent, ...c.accent2,
      Progress.instance.highQuality ? 1.0 : 0.0, 0.0,
    ];
    for (var i = 0; i < v.length; i++) {
      shader.setFloat(i, v[i].toDouble());
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter old) => old.c != c;
}

/// Frosted-glass pill button with a press-down spring and a gold hairline.
class GlassButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool primary;
  final EdgeInsets padding;
  final double radius;
  const GlassButton({
    super.key,
    required this.child,
    this.onTap,
    this.primary = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
    this.radius = 40,
  });
  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTap: enabled
          ? () {
              Audio.click();
              widget.onTap!();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.4,
          duration: const Duration(milliseconds: 200),
          child: Container(
            padding: widget.padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: widget.primary
                    ? [const Color(0xFFFFE7B0), const Color(0xFFE6A955)]
                    : [const Color(0x38FFFFFF), const Color(0x0FFFFFFF)],
              ),
              border: Border.all(color: widget.primary ? const Color(0xFFFFF3D6) : const Color(0x47FFE3A3), width: 1),
              boxShadow: widget.primary
                  ? [BoxShadow(color: kGoldDeep.withValues(alpha: 0.45), blurRadius: 28, spreadRadius: -4)]
                  : [const BoxShadow(color: Color(0x40000000), blurRadius: 16, spreadRadius: -6)],
            ),
            child: DefaultTextStyle(
              style: label(15, color: widget.primary ? const Color(0xFF2A1A05) : kText),
              child: IconTheme(
                data: IconThemeData(color: widget.primary ? const Color(0xFF2A1A05) : kText, size: 22),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small faceted gem used as the currency icon.
class GemIcon extends StatelessWidget {
  final double size;
  const GemIcon({super.key, this.size = 18});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _GemPainter());
}

class _GemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final top = Path()
      ..moveTo(w * 0.22, h * 0.18)
      ..lineTo(w * 0.78, h * 0.18)
      ..lineTo(w, h * 0.42)
      ..lineTo(0, h * 0.42)
      ..close();
    final bottom = Path()
      ..moveTo(0, h * 0.42)
      ..lineTo(w, h * 0.42)
      ..lineTo(w * 0.5, h)
      ..close();
    canvas.drawCircle(Offset(w / 2, h * 0.55), w * 0.7,
        Paint()..shader = RadialGradient(colors: [const Color(0x5539D7FF), const Color(0x0039D7FF)]).createShader(Rect.fromCircle(center: Offset(w / 2, h * 0.55), radius: w * 0.7)));
    canvas.drawPath(top, Paint()..color = const Color(0xFFA6F4FF));
    canvas.drawPath(bottom, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF4FD8FF), Color(0xFF2A62FF)]).createShader(Offset.zero & s));
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.5, h * 0.42)
          ..lineTo(w * 0.5, h)
          ..lineTo(w * 0.28, h * 0.42)
          ..close(),
        Paint()..color = const Color(0x55FFFFFF));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LumensChip extends StatelessWidget {
  const LumensChip({super.key});
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Progress.instance,
      builder: (_, __) => Container(
        padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
        decoration: BoxDecoration(
          color: const Color(0x26FFFFFF),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const GemIcon(size: 18),
          const SizedBox(width: 7),
          TweenAnimationBuilder<double>(
            tween: Tween(end: Progress.instance.lumens.toDouble()),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text('${v.round()}', style: label(15, spacing: 0.5)),
          ),
        ]),
      ),
    );
  }
}

/// Fade + gentle zoom between screens.
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 520),
      reverseTransitionDuration: const Duration(milliseconds: 380),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: c,
          child: ScaleTransition(scale: Tween(begin: 1.04, end: 1.0).animate(c), child: child),
        );
      },
    );

/// Three hero vials for the title screen, drawn with the real game shader.
class HeroVials extends StatefulWidget {
  const HeroVials({super.key});
  @override
  State<HeroVials> createState() => _HeroVialsState();
}

class _HeroVialsState extends State<HeroVials> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _t = ValueNotifier(0);
  final List<ui.FragmentShader> _s = List.generate(3, (_) => Shaders.vial.fragmentShader());
  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _t.value = d.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.expand(child: CustomPaint(painter: _HeroPainter(_s, _t)));
}

class _HeroPainter extends CustomPainter {
  final List<ui.FragmentShader> s;
  final ValueNotifier<double> t;
  _HeroPainter(this.s, this.t) : super(repaint: t);

  static const _sets = [
    [0, 4, 1, 4],
    [2, 2, 2, 2],
    [6, 7, 3, 0],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final vw = math.min(size.width / 4.2, size.height / 3.4);
    final vh = vw * 3.3;
    final time = t.value;
    for (var i = 0; i < 3; i++) {
      final sh = s[i];
      final x = size.width / 2 + (i - 1) * vw * 1.25 - vw / 2;
      final bob = math.sin(time * 1.1 + i * 1.7) * 6;
      final y = size.height / 2 - vh / 2 + bob + (i == 1 ? -vh * 0.06 : 0);
      final tilt = math.sin(time * 0.7 + i) * 0.05;
      final g = _geomCache[vw] ??= VialGeomLite(vw, vh);
      final cols = _sets[i];
      final sealed = i == 1;
      final up = Offset(-math.sin(tilt), -math.cos(tilt));
      final h4 = g.h4;
      final vals = <double>[
        vw, vh, time, up.dx, up.dy, //
        h4 * 0.25, h4 * 0.5, h4 * 0.75, h4 * 1.0,
      ];
      for (var k = 0; k < 4; k++) {
        final l = kLiquids[cols[k]];
        vals.addAll([l.r, l.g, l.b]);
      }
      vals.addAll([0, 0, 0, 0, i == 2 ? 0.6 + 0.4 * math.sin(time * 3) : 0.0, sealed ? 1.0 : 0.0, math.sin(time * 1.3 + i) * 0.12, 0.4, 1.0, 0.0, i * 0.3]);
      for (var k = 0; k < vals.length; k++) {
        sh.setFloat(k, vals[k].toDouble());
      }
      canvas.save();
      canvas.translate(x + vw / 2, y + vh / 2);
      canvas.rotate(tilt);
      canvas.translate(-vw / 2, -vh / 2);
      final glow = kLiquids[cols[3]].color;
      canvas.drawCircle(Offset(vw / 2, vh * 0.6), vw * 1.3,
          Paint()
            ..shader = RadialGradient(colors: [glow.withValues(alpha: 0.30), glow.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: Offset(vw / 2, vh * 0.6), radius: vw * 1.3))
            ..blendMode = BlendMode.plus);
      canvas.drawRect(Rect.fromLTWH(0, 0, vw, vh), Paint()..shader = sh);
      canvas.restore();
    }
  }

  static final Map<double, VialGeomLite> _geomCache = {};

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Upright-only geometry numbers for decorative vials.
class VialGeomLite {
  final double h4;
  VialGeomLite(double w, double h) : h4 = (0.955 * h - 0.08 * (w - 0.26 * w)) - (0.10 * h + 0.09 * h);
}
