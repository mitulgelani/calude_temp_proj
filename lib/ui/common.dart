import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/audio.dart';
import '../core/palette.dart';
import '../core/progress.dart';
import '../game/lumora_game.dart';

// ------------------------------------------------------------------ design tokens
const kInk = Color(0xFF1B1640); // dark text on light surfaces
const kInkSoft = Color(0xFF6E6A92);
const kText = Color(0xFFFFFFFF);
const kTextDim = Color(0xC7FFFFFF);
const kTextFaint = Color(0x80FFFFFF);
const kStar = Color(0xFFFFC233);
const kStarDeep = Color(0xFFFF9F1C);
const kCoral = Color(0xFFFF7A59);
const kPink = Color(0xFFFF3D7F);
const kCoralLip = Color(0xFFC4245E);
const kGem = Color(0xFF52E3FF);
const kFrost = Color(0x2EFFFFFF);
const kFrostLine = Color(0x40FFFFFF);

// legacy aliases (older call sites)
const kGold = kStar;
const kGoldDeep = kStarDeep;

/// Rounded display face for titles, numbers and buttons.
TextStyle display(double size, {Color color = kText, double spacing = 0, FontWeight weight = FontWeight.w600}) =>
    TextStyle(fontFamily: 'Fredoka', fontSize: size, color: color, letterSpacing: spacing, fontWeight: weight, height: 1.05);

/// Body / UI face.
TextStyle label(double size, {Color color = kText, double spacing = 0.1, FontWeight weight = FontWeight.w700}) =>
    TextStyle(fontFamily: 'Nunito', fontSize: size, color: color, letterSpacing: spacing, fontWeight: weight, height: 1.2);

const _softShadow = [Shadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 2))];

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
/// Pressable button. Primary = chunky candy pill with a 3D lip that squashes on
/// press; secondary = frosted glass.
class GlassButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool primary;
  final EdgeInsets padding;
  final double radius;
  final List<Color>? colors;
  final Color? lip;
  const GlassButton({
    super.key,
    required this.child,
    this.onTap,
    this.primary = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
    this.radius = 22,
    this.colors,
    this.lip,
  });
  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final primary = widget.primary;
    final lipH = primary ? 5.0 : 0.0;
    final press = _down ? lipH - 1 : 0.0;
    final fg = primary ? Colors.white : kText;
    final face = Container(
      padding: widget.padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: primary ? (widget.colors ?? const [kCoral, kPink]) : const [Color(0x38FFFFFF), Color(0x1FFFFFFF)],
        ),
        border: Border.all(color: primary ? const Color(0x59FFFFFF) : kFrostLine, width: 1.2),
      ),
      foregroundDecoration: primary
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x40FFFFFF), Color(0x00FFFFFF)],
                stops: [0.0, 0.5],
              ),
            )
          : null,
      child: DefaultTextStyle(
        style: display(17, color: fg, weight: FontWeight.w600).copyWith(shadows: primary ? const [Shadow(color: Color(0x40000000), blurRadius: 3, offset: Offset(0, 1))] : null),
        child: IconTheme(data: IconThemeData(color: fg, size: 22), child: widget.child),
      ),
    );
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
        opacity: enabled ? 1 : 0.42,
        duration: const Duration(milliseconds: 200),
        child: AnimatedScale(
          scale: _down && !primary ? 0.93 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: primary
              ? Container(
                  margin: EdgeInsets.only(top: press),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.radius),
                    color: widget.lip ?? kCoralLip,
                    boxShadow: [BoxShadow(color: (widget.colors?.last ?? kPink).withValues(alpha: 0.45), blurRadius: 24, offset: const Offset(0, 10), spreadRadius: -6)],
                  ),
                  padding: EdgeInsets.only(bottom: lipH - press),
                  child: face,
                )
              : face,
        ),
      ),
    );
  }
}

/// Square-ish frosted icon button.
class IconSquircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  const IconSquircle({super.key, required this.icon, this.onTap, this.size = 46});
  @override
  Widget build(BuildContext context) => GlassButton(
        onTap: onTap,
        radius: size * 0.34,
        padding: EdgeInsets.all((size - 24) / 2),
        child: Icon(icon, size: 24),
      );
}

/// A small frosted pill for labels like the chapter name or move count.
class Pill extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  const Pill({super.key, required this.child, this.color, this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 5)});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? const Color(0x24FFFFFF),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: const Color(0x30FFFFFF)),
        ),
        child: DefaultTextStyle(style: label(12.5, color: kText, weight: FontWeight.w800), child: child),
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
      ..moveTo(w * 0.24, h * 0.14)
      ..lineTo(w * 0.76, h * 0.14)
      ..lineTo(w, h * 0.40)
      ..lineTo(w * 0.5, h * 0.96)
      ..lineTo(0, h * 0.40)
      ..close();
    canvas.drawPath(outline.shift(Offset(0, h * 0.05)), Paint()..color = const Color(0x33000000));
    canvas.drawPath(
        outline,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7DF0FF), Color(0xFF2F7BFF)])
              .createShader(Offset.zero & s));
    final top = Path()
      ..moveTo(w * 0.24, h * 0.14)
      ..lineTo(w * 0.76, h * 0.14)
      ..lineTo(w, h * 0.40)
      ..lineTo(0, h * 0.40)
      ..close();
    canvas.drawPath(top, Paint()..color = const Color(0x66FFFFFF));
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.5, h * 0.40)
          ..lineTo(w * 0.5, h * 0.96)
          ..lineTo(w * 0.26, h * 0.40)
          ..close(),
        Paint()..color = const Color(0x40FFFFFF));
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
        height: 40,
        padding: const EdgeInsets.fromLTRB(9, 0, 14, 0),
        decoration: BoxDecoration(
          color: const Color(0x2EFFFFFF),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: kFrostLine, width: 1.2),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const GemIcon(size: 20),
          const SizedBox(width: 7),
          TweenAnimationBuilder<double>(
            tween: Tween(end: Progress.instance.lumens.toDouble()),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text('${v.round()}', style: display(17, weight: FontWeight.w600)),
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
/// "Lumora" logotype: chunky rounded letters, each tinted with a liquid colour,
/// with a soft 3D extrusion and a glossy highlight.
class LumoraLogo extends StatelessWidget {
  final double size;
  final Animation<double>? bob;
  const LumoraLogo({super.key, required this.size, this.bob});

  static const _letters = 'Lumora';
  static const _tints = [0xFFFF5C7A, 0xFFFFC233, 0xFF2EE0A6, 0xFF4FA3FF, 0xFFB07CFF, 0xFFFF7FCF];

  @override
  Widget build(BuildContext context) {
    Widget letter(int i) {
      final c = Color(_tints[i]);
      final style = display(size, weight: FontWeight.w700, spacing: 0);
      final deep = Color.lerp(c, const Color(0xFF1B1640), 0.45)!;
      return Stack(children: [
        // extrusion
        for (var k = 6; k >= 1; k--)
          Transform.translate(
            offset: Offset(0, k * size * 0.012),
            child: Text(_letters[i], style: style.copyWith(color: k == 6 ? const Color(0x55000000) : deep)),
          ),
        // face
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(c, Colors.white, 0.55)!, c, Color.lerp(c, const Color(0xFF1B1640), 0.12)!],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(r),
          child: Text(_letters[i], style: style),
        ),
      ]);
    }

    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < _letters.length; i++)
        bob == null
            ? letter(i)
            : AnimatedBuilder(
                animation: bob!,
                builder: (_, ch) => Transform.translate(
                  offset: Offset(0, math.sin(bob!.value * math.pi * 2 + i * 0.7) * size * 0.035),
                  child: ch,
                ),
                child: letter(i),
              ),
    ]);
    return row;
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
    final g = VialGeomLite(vw, vh);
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
      final h4 = g.h4;

      // soft contact shadow on the "floor" (shrinks as the vial bobs up)
      final floorY = size.height / 2 + vh / 2 + 14;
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
