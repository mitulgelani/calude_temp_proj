import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/audio.dart';
import '../core/palette.dart';
import '../core/progress.dart';
import '../game/lumora_game.dart';
import '../game/vial_geom.dart';

// ------------------------------------------------------------------ design tokens
// Flat, quiet chrome so the glass and liquid carry all the colour.
const kInk = Color(0xFF14112B); // primary dark (text on light, solid dark buttons)
const kInkSoft = Color(0xFF6B6785);
const kText = Color(0xFFFFFFFF);
const kTextDim = Color(0xB3FFFFFF);
const kTextFaint = Color(0x66FFFFFF);
const kStar = Color(0xFFFFC94D);
const kStarDeep = Color(0xFFFFB020);
const kDanger = Color(0xFFFF4D6A);
const kGem = Color(0xFF52E3FF);
const kSurface = Color(0x2E000000); // translucent dark control
const kSurfaceHi = Color(0x47000000);
const kHairline = Color(0x1FFFFFFF);
const kHairlineStrong = Color(0x33FFFFFF);

// legacy aliases (older call sites)
const kGold = kStar;
const kGoldDeep = kStarDeep;

/// Display style: titles and numbers.
TextStyle display(double size, {Color color = kText, double spacing = -0.4, FontWeight weight = FontWeight.w600}) =>
    TextStyle(fontFamily: 'Outfit', fontSize: size, color: color, letterSpacing: size >= 24 ? spacing : 0, fontWeight: weight, height: 1.1);

/// UI / body style.
TextStyle label(double size, {Color color = kText, double spacing = 0, FontWeight weight = FontWeight.w500}) =>
    TextStyle(fontFamily: 'Outfit', fontSize: size, color: color, letterSpacing: spacing, fontWeight: weight, height: 1.25);

/// Small tracked caps used sparingly for section eyebrows.
TextStyle eyebrow({Color color = kTextDim}) =>
    TextStyle(fontFamily: 'Outfit', fontSize: 11.5, color: color, letterSpacing: 1.6, fontWeight: FontWeight.w600, height: 1.2);

const _softShadow = [Shadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 1))];

// ------------------------------------------------------------------ backdrop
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

// ------------------------------------------------------------------ buttons
enum BtnKind { light, glass, ink, soft }

/// Flat pressable button. light = solid white (primary on the backdrop),
/// glass = translucent dark with a hairline, ink = solid dark (primary on white cards),
/// soft = pale grey (secondary on white cards).
class GlassButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool primary;
  final BtnKind? kind;
  final EdgeInsets padding;
  final double radius;
  const GlassButton({
    super.key,
    required this.child,
    this.onTap,
    this.primary = false,
    this.kind,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
    this.radius = 18,
  });
  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final kind = widget.kind ?? (widget.primary ? BtnKind.light : BtnKind.glass);
    final (Color bg, Color fg, Color? line) = switch (kind) {
      BtnKind.light => (Colors.white, kInk, null),
      BtnKind.glass => (_down ? kSurfaceHi : kSurface, kText, kHairline),
      BtnKind.ink => (kInk, Colors.white, null),
      BtnKind.soft => (const Color(0xFFF1F0F6), kInk, null),
    };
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
      child: AnimatedOpacity(
        opacity: enabled ? 1 : 0.38,
        duration: const Duration(milliseconds: 200),
        child: AnimatedScale(
          scale: _down ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Container(
            padding: widget.padding,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(widget.radius),
              border: line == null ? null : Border.all(color: line, width: 1),
              boxShadow: kind == BtnKind.light ? const [BoxShadow(color: Color(0x29000000), blurRadius: 24, offset: Offset(0, 8))] : null,
            ),
            child: DefaultTextStyle(
              style: label(16.5, color: fg, weight: FontWeight.w600),
              child: IconTheme(data: IconThemeData(color: fg, size: 22), child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round translucent icon button.
class IconSquircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  const IconSquircle({super.key, required this.icon, this.onTap, this.size = 44});
  @override
  Widget build(BuildContext context) => GlassButton(
        onTap: onTap,
        radius: size / 2,
        padding: EdgeInsets.all((size - 22) / 2),
        child: Icon(icon, size: 22),
      );
}

/// A small flat pill for labels like a tag or counter.
class Pill extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  const Pill({super.key, required this.child, this.color, this.padding = const EdgeInsets.symmetric(horizontal: 11, vertical: 5)});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? kSurface,
          borderRadius: BorderRadius.circular(40),
          border: color == null ? Border.all(color: kHairline) : null,
        ),
        child: DefaultTextStyle(style: label(12.5, color: kText, weight: FontWeight.w600), child: child),
      );
}

// ------------------------------------------------------------------ currency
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
    final outline = Path()
      ..moveTo(w * 0.24, h * 0.16)
      ..lineTo(w * 0.76, h * 0.16)
      ..lineTo(w, h * 0.40)
      ..lineTo(w * 0.5, h * 0.92)
      ..lineTo(0, h * 0.40)
      ..close();
    canvas.drawPath(outline, Paint()..color = const Color(0xFF4FB6FF));
    final top = Path()
      ..moveTo(w * 0.24, h * 0.16)
      ..lineTo(w * 0.76, h * 0.16)
      ..lineTo(w, h * 0.40)
      ..lineTo(0, h * 0.40)
      ..close();
    canvas.drawPath(top, Paint()..color = const Color(0xFF9EE2FF));
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.5, h * 0.40)
          ..lineTo(w * 0.5, h * 0.92)
          ..lineTo(w, h * 0.40)
          ..close(),
        Paint()..color = const Color(0xFF2F86F0));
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
        height: 44,
        padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
        decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(22), border: Border.all(color: kHairline)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const GemIcon(size: 17),
          const SizedBox(width: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(end: Progress.instance.lumens.toDouble()),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text('${v.round()}', style: label(16, weight: FontWeight.w600).copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()])),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ navigation
/// Fade + gentle zoom between screens.
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 460),
      reverseTransitionDuration: const Duration(milliseconds: 340),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: c,
          child: ScaleTransition(scale: Tween(begin: 1.03, end: 1.0).animate(c), child: child),
        );
      },
    );

// ------------------------------------------------------------------ title
/// "lumora" wordmark: clean lowercase type with a row of six liquid drops as the mark.
class LumoraLogo extends StatelessWidget {
  final double size;
  final Animation<double>? bob;
  const LumoraLogo({super.key, required this.size, this.bob});

  static const _drops = [0xFFFF3B5C, 0xFFFFC233, 0xFF1FD69A, 0xFF2F7BFF, 0xFF9B5CFF, 0xFFFF6EC7];

  @override
  Widget build(BuildContext context) {
    Widget drops(double t) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < _drops.length; i++)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: size * 0.045),
              child: Transform.translate(
                offset: Offset(0, math.sin(t * math.pi * 2 + i * 0.9) * size * 0.035),
                child: Container(
                  width: size * 0.12,
                  height: size * 0.12,
                  decoration: BoxDecoration(color: Color(_drops[i]), shape: BoxShape.circle),
                ),
              ),
            ),
        ]);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text('lumora', style: display(size, weight: FontWeight.w600, spacing: -size * 0.03).copyWith(shadows: _softShadow)),
      SizedBox(height: size * 0.16),
      bob == null ? drops(0) : AnimatedBuilder(animation: bob!, builder: (_, __) => drops(bob!.value)),
    ]);
  }
}

// ------------------------------------------------------------------ hero vials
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

  static const _shapes = [0, 1, 3];
  static final Map<String, VialGeom> _geoms = {};
  static const _sets = [
    [3, 4, 1, 0],
    [2, 2, 2, 2],
    [6, 7, 5, 4],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final vw = math.min(size.width / 4.4, size.height / 3.6);
    final vh = vw * 3.3;
    final time = t.value;
    for (var i = 0; i < 3; i++) {
      final sh = s[i];
      final x = size.width / 2 + (i - 1) * vw * 1.3 - vw / 2;
      final bob = math.sin(time * 1.1 + i * 1.7) * 7;
      final lift = i == 1 ? -vh * 0.07 : 0.0;
      final y = size.height / 2 - vh / 2 + bob + lift;
      final tilt = (i - 1) * 0.10 + math.sin(time * 0.7 + i) * 0.03;
      final cols = _sets[i];
      final sealed = i == 1;
      final up = Offset(-math.sin(tilt), -math.cos(tilt));
      final g = _geoms.putIfAbsent('$i|${vw.round()}', () => VialGeom(vw, vh, kShapes[_shapes[i]]));
      final h4 = g.h4;

      // soft contact shadow on the "floor" (shrinks as the vial bobs up)
      final floorY = size.height / 2 + vh * 0.47;
      final k = 1.0 - (bob + lift).abs() / (vh * 0.2);
      final sr = Rect.fromCenter(center: Offset(x + vw / 2, floorY), width: vw * 1.05 * k, height: vw * 0.26 * k);
      canvas.drawOval(sr, Paint()
        ..color = Color.fromRGBO(10, 5, 30, 0.32 * k)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));

      final vals = <double>[
        vw, vh, time, up.dx, up.dy, //
        h4 * 0.25, h4 * 0.5, h4 * 0.75, h4 * 1.0,
      ];
      for (var k2 = 0; k2 < 4; k2++) {
        final l = kLiquids[cols[k2]];
        vals.addAll([l.r, l.g, l.b]);
      }
      // hid x4, sel, seal, slosh, fizz, alpha, reflect, seed
      vals.addAll([0, 0, 0, 0, 0.0, sealed ? 1.0 : 0.0, math.sin(time * 1.3 + i) * 0.10, i == 2 ? 0.6 : 0.0, 1.0, 0.0, i * 0.3]);
      vals.addAll(g.uniforms);
      for (var k2 = 0; k2 < vals.length; k2++) {
        sh.setFloat(k2, vals[k2].toDouble());
      }
      canvas.save();
      canvas.translate(x + vw / 2, y + vh / 2);
      canvas.rotate(tilt);
      canvas.translate(-vw / 2, -vh / 2);
      canvas.drawRect(Rect.fromLTWH(0, 0, vw, vh), Paint()..shader = sh);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Upright-only geometry numbers for decorative vials.
class VialGeomLite {
  final double h4;
  VialGeomLite(double w, double h) : h4 = (0.955 * h - 0.08 * (w - 0.26 * w)) - (0.10 * h + 0.09 * h);
}

/// Soft drop shadow helper for text on busy backgrounds.
List<Shadow> get softTextShadow => _softShadow;
