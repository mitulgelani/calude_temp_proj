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
// Casual-premium kit: gold-rimmed candy buttons, bevelled purple panels, chunky
// outlined lettering. Everything is drawn in code.
const kNavy = Color(0xFF0B0E3A);
const kPurpleHi = Color(0xFF8A5CFF);
const kPurple = Color(0xFF6A3BEF);
const kPurpleDeep = Color(0xFF4A22CC);
const kPurpleWell = Color(0xFF2E1990);
const kGoldHi = Color(0xFFFFE680);
const kGoldMid = Color(0xFFFFC23D);
const kGoldLow = Color(0xFFE08A1C);
const kOutline = Color(0xFF1B0F52);
const kCream = Color(0xFFFFF6E2);
const kCreamLow = Color(0xFFF2D9A8);
const kBrown = Color(0xFF5B2A0C);
const kStar = Color(0xFFFFC233);
const kStarDeep = Color(0xFFFF9F1C);
const kDanger = Color(0xFFFF4D6A);
const kInk = Color(0xFF1B0F52);
const kInkSoft = Color(0xFF6B6785);
const kText = Color(0xFFFFFFFF);
const kTextDim = Color(0xCCFFFFFF);
const kTextFaint = Color(0x80FFFFFF);
const kHairline = Color(0x1FFFFFFF);
const kGold = kStar;
const kGoldDeep = kStarDeep;

/// Chunky display text (Lilita One), plain.
TextStyle display(double size, {Color color = kText, double spacing = 0, FontWeight weight = FontWeight.w400}) =>
    TextStyle(fontFamily: 'Lilita', fontSize: size, color: color, letterSpacing: spacing, height: 1.1);

/// Body text.
TextStyle label(double size, {Color color = kText, double spacing = 0, FontWeight weight = FontWeight.w600}) =>
    TextStyle(fontFamily: 'Outfit', fontSize: size, color: color, letterSpacing: spacing, fontWeight: weight, height: 1.25);

TextStyle eyebrow({Color color = kTextDim}) =>
    TextStyle(fontFamily: 'Lilita', fontSize: 13, color: color, letterSpacing: 1.2, height: 1.2);

const _softShadow = [Shadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 2))];

/// Game lettering: dark outline, drop shadow, solid or gradient fill, optional white outer stroke.
class GameText extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final List<Color>? gradient;
  final Color outline;
  final double stroke;
  final Color? outerStroke;
  final TextAlign align;
  const GameText(this.text,
      {super.key,
      this.size = 24,
      this.color = Colors.white,
      this.gradient,
      this.outline = kOutline,
      this.stroke = 0,
      this.outerStroke,
      this.align = TextAlign.center});

  @override
  Widget build(BuildContext context) {
    final sw = stroke > 0 ? stroke : size * 0.11;
    final base = TextStyle(fontFamily: 'Lilita', fontSize: size, height: 1.05, letterSpacing: size * 0.01);
    Paint strokeP(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    final fill = gradient == null
        ? Text(text, textAlign: align, style: base.copyWith(color: color))
        : ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: gradient!).createShader(r),
            child: Text(text, textAlign: align, style: base.copyWith(color: Colors.white)),
          );
    return Stack(alignment: Alignment.center, children: [
      Transform.translate(
        offset: Offset(0, size * 0.075),
        child: Text(text, textAlign: align, style: base.copyWith(foreground: strokeP(outerStroke == null ? outline : outline, (outerStroke == null ? sw : sw * 2.1) * 2))),
      ),
      if (outerStroke != null) Text(text, textAlign: align, style: base.copyWith(foreground: strokeP(outerStroke!, sw * 2.1 * 2))),
      Text(text, textAlign: align, style: base.copyWith(foreground: strokeP(outline, sw * 2))),
      fill,
    ]);
  }
}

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
enum Candy { green, orange, purple, red, blue, navy }

class _CandyPal {
  final Color top, bottom, lip, outline;
  const _CandyPal(this.top, this.bottom, this.lip, this.outline);
}

const _pals = {
  Candy.green: _CandyPal(Color(0xFF8DF53C), Color(0xFF2BBF1B), Color(0xFF178A10), Color(0xFF0F5A0A)),
  Candy.orange: _CandyPal(Color(0xFFFFA244), Color(0xFFF25512), Color(0xFFB33A07), Color(0xFF7A2604)),
  Candy.purple: _CandyPal(Color(0xFF9C74FF), Color(0xFF5E30EA), Color(0xFF3B1AA6), Color(0xFF22106A)),
  Candy.red: _CandyPal(Color(0xFFFF6B6B), Color(0xFFDB1F31), Color(0xFF98101F), Color(0xFF5E0812)),
  Candy.blue: _CandyPal(Color(0xFF45D0FF), Color(0xFF1C7EF2), Color(0xFF1252B3), Color(0xFF0A2F6E)),
  Candy.navy: _CandyPal(Color(0xFF3A3F9E), Color(0xFF23277A), Color(0xFF151857), Color(0xFF0B0D33)),
};

Color candyOutline(Candy c) => _pals[c]!.outline;

/// The signature 3D button: gold rim, glossy candy body, a darker lip underneath
/// that squashes when pressed, and a soft drop shadow.
class CandyButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Candy candy;
  final double radius;
  final EdgeInsets padding;
  final bool rim;
  final double lip;
  const CandyButton({
    super.key,
    required this.child,
    this.onTap,
    this.candy = Candy.green,
    this.radius = 26,
    this.padding = const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
    this.rim = true,
    this.lip = 6,
    this.shine = false,
  });
  final bool shine;
  @override
  State<CandyButton> createState() => _CandyButtonState();
}

class _CandyButtonState extends State<CandyButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final pal = _pals[widget.candy]!;
    final enabled = widget.onTap != null;
    final press = _down ? widget.lip * 0.7 : 0.0;
    final r = widget.radius;
    final rimW = widget.rim ? 3.5 : 0.0;
    final body = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r - rimW),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [pal.top, pal.bottom], stops: const [0.0, 0.85]),
        border: const Border(top: BorderSide(color: Color(0x66FFFFFF), width: 1.5), bottom: BorderSide(color: Color(0x33000000), width: 2)),
      ),
      child: Stack(children: [
        // inner gloss band across the upper half
        Positioned(
          left: 6,
          right: 6,
          top: 4,
          child: Container(
            height: 14,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(r),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x73FFFFFF), Color(0x00FFFFFF)]),
            ),
          ),
        ),
        // tiny specular dot in the top-left corner
        Positioned(left: r * 0.45, top: 6, child: Container(width: 8, height: 5, decoration: BoxDecoration(color: const Color(0xCCFFFFFF), borderRadius: BorderRadius.circular(4)))),
        Padding(padding: widget.padding, child: IconTheme(data: const IconThemeData(color: Colors.white, size: 26, shadows: [Shadow(color: Color(0x99000000), offset: Offset(0, 2), blurRadius: 2)]), child: widget.child)),
      ]),
    );
    final core = Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(r - rimW), color: pal.lip),
      padding: EdgeInsets.only(bottom: widget.lip - press),
      margin: EdgeInsets.only(top: press),
      child: widget.shine ? Shine(radius: r - rimW, child: body) : body,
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
        opacity: enabled ? 1 : 0.5,
        duration: const Duration(milliseconds: 180),
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 90),
          child: Container(
            padding: EdgeInsets.all(rimW),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(r),
              gradient: widget.rim ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kGoldHi, kGoldMid, kGoldLow]) : null,
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 6))],
            ),
            child: core,
          ),
        ),
      ),
    );
  }
}

/// Square candy icon button (toolbar, settings, back) with an optional badge.
class IconTile extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Candy candy;
  final Widget? badge;
  final bool rim;
  const IconTile({super.key, required this.icon, this.onTap, this.size = 64, this.candy = Candy.purple, this.badge, this.rim = true});
  @override
  Widget build(BuildContext context) {
    final b = CandyButton(
      onTap: onTap,
      candy: candy,
      rim: rim,
      radius: size * 0.30,
      lip: size * 0.08,
      padding: EdgeInsets.all(size * 0.17),
      child: Icon(icon, size: size * 0.40),
    );
    if (badge == null) return b;
    return Stack(clipBehavior: Clip.none, children: [b, Positioned(right: -size * 0.12, bottom: -size * 0.10, child: badge!)]);
  }
}

/// Kept for older call sites: maps to the candy kit.
class IconSquircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  const IconSquircle({super.key, required this.icon, this.onTap, this.size = 50});
  @override
  Widget build(BuildContext context) => IconTile(icon: icon, onTap: onTap, size: size);
}

/// Red count badge (e.g. free undos left).
class CountBadge extends StatelessWidget {
  final String text;
  final double size;
  const CountBadge(this.text, {super.key, this.size = 26});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFF4A6E), Color(0xFFC0123A)]),
          border: Border.all(color: const Color(0xFF5A0A1C), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 4, offset: Offset(0, 2))],
        ),
        child: GameText(text, size: size * 0.55, outline: const Color(0xFF5A0A1C)),
      );
}

/// Cream price tag with a gem.
class PriceTag extends StatelessWidget {
  final int cost;
  const PriceTag(this.cost, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(5, 1, 7, 1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kCream, kCreamLow]),
          border: Border.all(color: kBrown.withValues(alpha: 0.55), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 4, offset: Offset(0, 2))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const GemIcon(size: 14),
          const SizedBox(width: 3),
          Text('$cost', style: display(14, color: kBrown)),
        ]),
      );
}

/// Bevelled purple panel with a gold frame.
class GoldPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final bool frame;
  const GoldPanel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.radius = 30, this.frame = true});
  @override
  Widget build(BuildContext context) {
    final f = frame ? 5.0 : 0.0;
    return Container(
      padding: EdgeInsets.all(f),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: frame ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kGoldHi, kGoldMid, kGoldLow]) : null,
        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 30, offset: Offset(0, 14))],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius - f),
          color: kPurpleDeep,
        ),
        padding: const EdgeInsets.only(bottom: 5),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius - f),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7A4DFA), Color(0xFF5A2DE3)]),
            border: const Border(top: BorderSide(color: Color(0x66C8B5FF), width: 2)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Recessed dark well inside a panel.
class Well extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  const Well({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.radius = 26});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF26137A), Color(0xFF341C9E)]),
          border: const Border(bottom: BorderSide(color: Color(0x40B9A2FF), width: 2)),
        ),
        child: child,
      );
}

/// Title tab that sits on top of a panel.
class HeaderTab extends StatelessWidget {
  final String text;
  final double size;
  const HeaderTab(this.text, {super.key, this.size = 36});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18), bottom: Radius.circular(30)),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kGoldHi, kGoldMid, kGoldLow]),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 6))],
        ),
        child: Container(
          padding: EdgeInsets.fromLTRB(size * 0.9, size * 0.28, size * 0.9, size * 0.38),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(top: Radius.circular(14), bottom: Radius.circular(26)),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8457FF), Color(0xFF5226DE)]),
          ),
          child: GameText(text, size: size),
        ),
      );
}

/// Round red close button with a gold rim.
class CloseButtonCandy extends StatelessWidget {
  final VoidCallback onTap;
  final double size;
  const CloseButtonCandy({super.key, required this.onTap, this.size = 52});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CandyButton(
          onTap: onTap,
          candy: Candy.red,
          radius: size / 2,
          lip: 4,
          padding: EdgeInsets.zero,
          child: SizedBox(width: size - 7, height: size - 11, child: CustomPaint(painter: _XPainter())),
        ),
      );
}

class _XPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final k = s.shortestSide * 0.24;
    final ctr = s.center(Offset.zero);
    for (final w in [k * 0.62, k * 0.38]) {
      final p = Paint()
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = w > k * 0.5 ? const Color(0xFF5E0812) : Colors.white;
      final d = k * 1.05;
      c.drawLine(ctr + Offset(-d, -d + 1), ctr + Offset(d, d + 1), p);
      c.drawLine(ctr + Offset(d, -d + 1), ctr + Offset(-d, d + 1), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pill toggle: green ON with a gold knob, grey OFF.
class CandySwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const CandySwitch({super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () {
          Audio.click();
          onChanged(!value);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 96,
          height: 44,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kGoldHi, kGoldLow]),
            boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 3))],
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(21),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: value ? const [Color(0xFF1E9E12), Color(0xFF3FD423)] : const [Color(0xFF5B5675), Color(0xFF7F7A9C)],
              ),
            ),
            child: Stack(children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                alignment: value ? Alignment.centerLeft : Alignment.centerRight,
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: GameText(value ? 'ON' : 'OFF', size: 16, outline: const Color(0xFF0F3A0A))),
              ),
              AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(center: Alignment(-0.35, -0.45), colors: [Color(0xFFFFF0A0), kGoldMid, kGoldLow], stops: [0.0, 0.55, 1.0]),
                    border: Border.all(color: const Color(0xFFB0600E), width: 1.5),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// Legacy flat button name, now a candy button.
class GlassButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool primary;
  final EdgeInsets padding;
  final double radius;
  const GlassButton({super.key, required this.child, this.onTap, this.primary = false, this.padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 12), this.radius = 22});
  @override
  Widget build(BuildContext context) => CandyButton(onTap: onTap, candy: primary ? Candy.green : Candy.purple, padding: padding, radius: radius, child: child);
}

// ------------------------------------------------------------------ currency
/// Faceted 3D gem used as the currency icon.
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
    Path poly(List<double> xy) {
      final p = Path()..moveTo(xy[0] * w, xy[1] * h);
      for (var i = 2; i < xy.length; i += 2) {
        p.lineTo(xy[i] * w, xy[i + 1] * h);
      }
      return p..close();
    }

    final outline = poly([0.22, 0.12, 0.78, 0.12, 1.0, 0.38, 0.5, 0.95, 0.0, 0.38]);
    canvas.drawPath(outline.shift(Offset(0, h * 0.06)), Paint()..color = const Color(0x55000000));
    canvas.drawPath(outline, Paint()..color = const Color(0xFF0B2A6E)..style = PaintingStyle.stroke..strokeWidth = w * 0.11..strokeJoin = StrokeJoin.round);
    canvas.drawPath(poly([0.0, 0.38, 1.0, 0.38, 0.5, 0.95]), Paint()..color = const Color(0xFF1F7BFF));
    canvas.drawPath(poly([0.22, 0.38, 0.5, 0.95, 0.0, 0.38]), Paint()..color = const Color(0xFF3FA0FF));
    canvas.drawPath(poly([0.5, 0.38, 0.78, 0.38, 0.5, 0.95]), Paint()..color = const Color(0xFF1560E0));
    canvas.drawPath(poly([0.22, 0.12, 0.78, 0.12, 1.0, 0.38, 0.0, 0.38]), Paint()..color = const Color(0xFF7FD8FF));
    canvas.drawPath(poly([0.36, 0.12, 0.64, 0.12, 0.70, 0.38, 0.30, 0.38]), Paint()..color = const Color(0xFFC8F2FF));
    canvas.drawCircle(Offset(w * 0.30, h * 0.24), w * 0.06, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Cream currency chip with the gem overlapping its left end.
class LumensChip extends StatelessWidget {
  /// Shown instead of the live balance (used while reward gems are flying in).
  final int? value;
  const LumensChip({super.key, this.value});
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Progress.instance,
      builder: (_, __) => CreamChip(
        icon: const GemIcon(size: 40),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: (value ?? Progress.instance.lumens).toDouble()),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => Text('${v.round()}', style: display(22, color: kBrown)),
        ),
      ),
    );
  }
}

class CreamChip extends StatelessWidget {
  final Widget icon;
  final Widget child;
  const CreamChip({super.key, required this.icon, required this.child});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 46,
        child: Stack(alignment: Alignment.centerLeft, clipBehavior: Clip.none, children: [
          Container(
            margin: const EdgeInsets.only(left: 18),
            height: 38,
            constraints: const BoxConstraints(minWidth: 92),
            padding: const EdgeInsets.fromLTRB(30, 0, 16, 0),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, kCream, kCreamLow]),
              border: Border.all(color: const Color(0x55804010), width: 1.5),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 4))],
            ),
            child: child,
          ),
          icon,
        ]),
      );
}

/// Small pill label (kept for older call sites).
class Pill extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  const Pill({super.key, required this.child, this.color, this.padding = const EdgeInsets.symmetric(horizontal: 11, vertical: 5)});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: color ?? const Color(0x33000000), borderRadius: BorderRadius.circular(40)),
        child: DefaultTextStyle(style: display(13), child: child),
      );
}

/// Navy level plate with a purple rim ("Level 12").
class LevelPlate extends StatelessWidget {
  final String text;
  const LevelPlate(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFA27BFF), Color(0xFF5A2FE0)]),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 4))],
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 8),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), color: const Color(0xFF1A1760)),
          child: GameText(text, size: 24),
        ),
      );
}

// ------------------------------------------------------------------ stage pieces
/// Glowing 3D pedestal disc with slowly turning light rays behind it.
class Pedestal extends StatefulWidget {
  final double width;
  final Color glow;
  final bool rays;
  const Pedestal({super.key, required this.width, this.glow = const Color(0xFFB08CFF), this.rays = true});
  @override
  State<Pedestal> createState() => _PedestalState();
}

class _PedestalState extends State<Pedestal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(size: Size(widget.width, widget.width * 0.32), painter: _PedestalPainter(_c.value, widget.glow, widget.rays)),
      );
}

class _PedestalPainter extends CustomPainter {
  final double t;
  final Color glow;
  final bool rays;
  _PedestalPainter(this.t, this.glow, this.rays);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final top = Rect.fromCenter(center: Offset(w / 2, h * 0.38), width: w, height: h * 0.62);
    final side = top.shift(Offset(0, h * 0.22));
    c.drawOval(side.inflate(4).shift(const Offset(0, 10)), Paint()
      ..color = const Color(0x88000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    c.drawRect(Rect.fromLTRB(top.left, top.center.dy, top.right, side.center.dy), Paint()..color = const Color(0xFF3A1BB5));
    c.drawOval(side, Paint()..color = const Color(0xFF3A1BB5));
    c.drawOval(top, Paint()
      ..shader = RadialGradient(center: const Alignment(0, -0.3), radius: 0.8, colors: [const Color(0xFF8B63FF), const Color(0xFF5B2EEA)]).createShader(top));
    c.drawOval(top.deflate(1), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0x99D6C8FF));
    c.drawOval(Rect.fromCenter(center: top.center.translate(0, -h * 0.02), width: w * 0.62, height: h * 0.30), Paint()
      ..color = glow.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
  }

  @override
  bool shouldRepaint(covariant _PedestalPainter o) => o.t != t;
}

/// Soft rotating light rays (for reward moments and the title stage).
class LightRays extends StatefulWidget {
  final double size;
  final Color color;
  const LightRays({super.key, required this.size, this.color = const Color(0xFFB79BFF)});
  @override
  State<LightRays> createState() => _LightRaysState();
}

class _LightRaysState extends State<LightRays> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 30))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(size: Size.square(widget.size), painter: _RaysPainter(_c.value, widget.color)),
        ),
      );
}

class _RaysPainter extends CustomPainter {
  final double t;
  final Color color;
  _RaysPainter(this.t, this.color);
  @override
  void paint(Canvas c, Size s) {
    final ctr = s.center(Offset.zero);
    final r = s.width / 2;
    final shader = RadialGradient(colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0.0)]).createShader(Rect.fromCircle(center: ctr, radius: r));
    final p = Paint()..shader = shader;
    const n = 12;
    for (var i = 0; i < n; i++) {
      final a = (i / n + t) * math.pi * 2;
      final path = Path()
        ..moveTo(ctr.dx, ctr.dy)
        ..lineTo(ctr.dx + r * math.cos(a - 0.09), ctr.dy + r * math.sin(a - 0.09))
        ..lineTo(ctr.dx + r * math.cos(a + 0.09), ctr.dy + r * math.sin(a + 0.09))
        ..close();
      c.drawPath(path, p);
    }
    c.drawCircle(ctr, r * 0.45, Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.5), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: ctr, radius: r * 0.45)));
  }

  @override
  bool shouldRepaint(covariant _RaysPainter o) => o.t != t;
}

/// Confetti + sparkle shower for wins.
class Confetti extends StatefulWidget {
  const Confetti({super.key});
  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 5))..forward();
  final _rnd = math.Random();
  late final List<List<double>> _bits = List.generate(110, (i) => [
        _rnd.nextDouble(), // x
        -0.1 - _rnd.nextDouble() * 0.5, // y start
        0.25 + _rnd.nextDouble() * 0.35, // fall speed
        _rnd.nextDouble() * 6.28, // phase
        4 + _rnd.nextDouble() * 6, // size
        (_rnd.nextInt(5)).toDouble(), // colour
        _rnd.nextDouble() < 0.18 ? 1 : 0, // sparkle star
      ]);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_c.value * 5, _bits))),
      );
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  final List<List<double>> bits;
  _ConfettiPainter(this.t, this.bits);
  static const _cols = [Color(0xFFFFB020), Color(0xFF4A5BFF), Color(0xFFFF5C8A), Color(0xFF2EE0A6), Color(0xFFFFFFFF)];
  @override
  void paint(Canvas c, Size s) {
    final p = Paint();
    for (final b in bits) {
      final y = (b[1] + b[2] * t) * s.height;
      if (y > s.height + 20) continue;
      final x = b[0] * s.width + math.sin(t * 2 + b[3]) * 18;
      final fade = (1.0 - math.max(0.0, t - 3.6) / 1.4).clamp(0.0, 1.0).toDouble();
      if (b[6] > 0.5) {
        final tw = 0.5 + 0.5 * math.sin(t * 9 + b[3]);
        p.color = Colors.white.withValues(alpha: fade * tw);
        final k = b[4] * 0.9;
        c.drawRect(Rect.fromCenter(center: Offset(x, y), width: k * 0.35, height: k * 2.2), p);
        c.drawRect(Rect.fromCenter(center: Offset(x, y), width: k * 2.2, height: k * 0.35), p);
        continue;
      }
      p.color = _cols[b[5].toInt()].withValues(alpha: fade);
      c.save();
      c.translate(x, y);
      c.rotate(t * 3 + b[3]);
      c.scale(1, 0.4 + 0.6 * math.cos(t * 5 + b[3]).abs());
      c.drawRect(Rect.fromCenter(center: Offset.zero, width: b[4], height: b[4]), p);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter o) => o.t != t;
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
/// "LUMORA" logotype: chunky outlined cream letters over a glossy purple badge
/// with a gold "LIQUID SORT" ribbon.
class LumoraLogo extends StatelessWidget {
  final double size;
  final Animation<double>? bob;
  const LumoraLogo({super.key, required this.size, this.bob});

  @override
  Widget build(BuildContext context) {
    Widget logo(double t) => Transform.translate(
          offset: Offset(0, math.sin(t * math.pi * 2) * size * 0.04),
          child: Stack(alignment: Alignment.topCenter, clipBehavior: Clip.none, children: [
            // badge behind
            Positioned(
              top: size * 0.34,
              child: Container(
                width: size * 4.2,
                height: size * 1.25,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(size),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB07CFF), Color(0xFF6A2FE8), Color(0xFF4A1BB8)]),
                  border: Border.all(color: kGoldMid, width: 3.5),
                  boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 18, offset: Offset(0, 10))],
                ),
                child: Align(
                  alignment: const Alignment(0, -0.75),
                  child: Container(
                    width: size * 3.4,
                    height: size * 0.18,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(size), color: const Color(0x40FFFFFF)),
                  ),
                ),
              ),
            ),
            Positioned(top: -size * 0.3, left: -size * 0.6, right: -size * 0.6, bottom: -size * 0.2, child: const Twinkles(count: 7)),
            Column(mainAxisSize: MainAxisSize.min, children: [
              GameText('LUMORA', size: size * 1.05, gradient: const [Colors.white, Color(0xFFFFF1E2), Color(0xFFFFC9A8)], outline: const Color(0xFF1F2E9E), stroke: size * 0.10),
              Transform.translate(
                offset: Offset(0, -size * 0.06),
                child: GameText('LIQUID SORT', size: size * 0.62, gradient: const [Color(0xFFFFF27A), Color(0xFFFFC21F), Color(0xFFFF9500)], outline: const Color(0xFF1F2E9E), stroke: size * 0.07),
              ),
            ]),
          ]),
        );
    return Shine(period: 4.5, child: bob == null ? logo(0) : AnimatedBuilder(animation: bob!, builder: (_, __) => logo(bob!.value)));
  }
}

// ------------------------------------------------------------------ polish
/// A diagonal light sweep that glides across its child every [period] seconds,
/// only where the child is painted.
class Shine extends StatefulWidget {
  final Widget child;
  final double period;
  final double radius;
  final double delay;
  const Shine({super.key, required this.child, this.period = 3.2, this.radius = 0, this.delay = 0});
  @override
  State<Shine> createState() => _ShineState();
}

class _ShineState extends State<Shine> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: (widget.period * 1000).round()))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Progress.instance.highQuality) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) {
        final k = ((_c.value + widget.delay) % 1.0) / 0.28; // sweep lasts 28% of the period
        if (k > 1) return child!;
        final x = -1.6 + 3.2 * Curves.easeInOut.transform(k);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment(x - 0.5, -1),
            end: Alignment(x + 0.5, 1),
            colors: const [Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x8CFFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF)],
            stops: const [0.0, 0.40, 0.5, 0.60, 1.0],
          ).createShader(r),
          child: child,
        );
      },
    );
  }
}

/// Four-point sparkles that pop in and out around an element.
class Twinkles extends StatefulWidget {
  final int count;
  final Color color;
  final double maxSize;
  const Twinkles({super.key, this.count = 6, this.color = Colors.white, this.maxSize = 14});
  @override
  State<Twinkles> createState() => _TwinklesState();
}

class _TwinklesState extends State<Twinkles> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  late final List<List<double>> _pts;
  @override
  void initState() {
    super.initState();
    final r = math.Random(widget.count * 7 + widget.maxSize.round());
    _pts = List.generate(widget.count, (_) => [r.nextDouble(), r.nextDouble(), r.nextDouble(), 0.5 + r.nextDouble() * 0.5]);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(size: Size.infinite, painter: _TwinklePainter(_c.value, _pts, widget.color, widget.maxSize)),
        ),
      );
}

void drawSparkle(Canvas c, Offset p, double r, Color col) {
  final path = Path()
    ..moveTo(p.dx, p.dy - r)
    ..quadraticBezierTo(p.dx, p.dy, p.dx + r * 0.32, p.dy)
    ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + r)
    ..quadraticBezierTo(p.dx, p.dy, p.dx - r * 0.32, p.dy)
    ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - r)
    ..moveTo(p.dx - r, p.dy)
    ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - r * 0.32)
    ..quadraticBezierTo(p.dx, p.dy, p.dx + r, p.dy)
    ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + r * 0.32)
    ..quadraticBezierTo(p.dx, p.dy, p.dx - r, p.dy);
  c.drawCircle(p, r * 0.9, Paint()
    ..color = col.withValues(alpha: col.a * 0.35)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.5));
  c.drawPath(path, Paint()..color = col);
}

class _TwinklePainter extends CustomPainter {
  final double t;
  final List<List<double>> pts;
  final Color color;
  final double maxSize;
  _TwinklePainter(this.t, this.pts, this.color, this.maxSize);
  @override
  void paint(Canvas c, Size s) {
    for (final p in pts) {
      final ph = (t * p[3] * 2 + p[2]) % 1.0;
      final k = math.sin(ph * math.pi);
      if (k < 0.05) continue;
      final r = maxSize * k * k * p[3];
      drawSparkle(c, Offset(p[0] * s.width, p[1] * s.height), r, color.withValues(alpha: k));
    }
  }

  @override
  bool shouldRepaint(covariant _TwinklePainter o) => o.t != t;
}

/// 3D ribbon banner with folded tails.
class Ribbon extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  final Color deep;
  const Ribbon(this.text, {super.key, this.size = 18, this.color = const Color(0xFFFF4D7A), this.deep = const Color(0xFFA0123E)});
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _RibbonPainter(color, deep),
        child: Padding(
          padding: EdgeInsets.fromLTRB(size * 1.7, size * 0.35, size * 1.7, size * 0.55),
          child: GameText(text, size: size, outline: Color.lerp(deep, Colors.black, 0.35)!),
        ),
      );
}

class _RibbonPainter extends CustomPainter {
  final Color color, deep;
  _RibbonPainter(this.color, this.deep);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final tail = h * 0.9;
    final drop = h * 0.28;
    // tails (behind)
    for (final dir in [-1.0, 1.0]) {
      final x0 = dir < 0 ? tail * 0.55 : w - tail * 0.55;
      final xe = dir < 0 ? -tail * 0.25 : w + tail * 0.25;
      final path = Path()
        ..moveTo(x0, drop)
        ..lineTo(xe, drop)
        ..lineTo(xe + dir * -tail * 0.35, drop + h * 0.5)
        ..lineTo(xe, h + drop)
        ..lineTo(x0, h + drop)
        ..close();
      c.drawPath(path.shift(const Offset(0, 3)), Paint()..color = const Color(0x55000000));
      c.drawPath(path, Paint()..color = Color.lerp(color, deep, 0.55)!);
      // fold shadow
      final fold = Path()
        ..moveTo(x0, h)
        ..lineTo(x0 + dir * -tail * 0.0, h + drop)
        ..lineTo(x0 + dir * tail * 0.45, h)
        ..close();
      c.drawPath(fold, Paint()..color = Color.lerp(deep, Colors.black, 0.35)!);
    }
    // main band with a gentle arch
    final band = Path()
      ..moveTo(tail * 0.3, 0)
      ..quadraticBezierTo(w / 2, -h * 0.12, w - tail * 0.3, 0)
      ..lineTo(w - tail * 0.3, h)
      ..quadraticBezierTo(w / 2, h - h * 0.12, tail * 0.3, h)
      ..close();
    c.drawPath(band.shift(const Offset(0, 4)), Paint()..color = const Color(0x66000000));
    c.drawPath(band, Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Colors.white, 0.25)!, color, deep]).createShader(Offset.zero & s));
    c.drawPath(band, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Color.lerp(deep, Colors.black, 0.3)!);
    // stitched highlight line
    final stitch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x66FFFFFF);
    final sp = Path()
      ..moveTo(tail * 0.45, h * 0.16)
      ..quadraticBezierTo(w / 2, h * 0.16 - h * 0.12, w - tail * 0.45, h * 0.16);
    for (final m in sp.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        c.drawPath(m.extractPath(d, d + 5), stitch);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// One decorative vial drawn with the real game shader (collection screen, menus).
class VialPreview extends StatefulWidget {
  final VialShape shape;
  final List<int> colors; // 4 liquid indices, bottom to top
  final bool sealed;
  final bool locked;
  const VialPreview({super.key, required this.shape, required this.colors, this.sealed = false, this.locked = false});
  @override
  State<VialPreview> createState() => _VialPreviewState();
}

class _VialPreviewState extends State<VialPreview> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _t = ValueNotifier(0);
  late final ui.FragmentShader _s = Shaders.vial.fragmentShader();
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
  Widget build(BuildContext context) => CustomPaint(size: Size.infinite, painter: _PreviewPainter(_s, _t, widget));
}

class _PreviewPainter extends CustomPainter {
  final ui.FragmentShader s;
  final ValueNotifier<double> t;
  final VialPreview w;
  _PreviewPainter(this.s, this.t, this.w) : super(repaint: t);
  @override
  void paint(Canvas canvas, Size size) {
    final vh = size.height;
    final vw = math.min(size.width, vh / 3.3);
    final g = VialGeom(vw, vh, w.shape);
    final h4 = g.h4;
    final vals = <double>[vw, vh, t.value, 0, -1];
    if (w.locked) {
      vals.addAll([-1e5, -1e5, -1e5, -1e5]);
    } else {
      vals.addAll([h4 * 0.25, h4 * 0.5, h4 * 0.75, h4]);
    }
    for (var k = 0; k < 4; k++) {
      final l = kLiquids[w.colors[k]];
      vals.addAll([l.r, l.g, l.b]);
    }
    vals.addAll([0, 0, 0, 0, 0, w.sealed && !w.locked ? 1.0 : 0.0, 0, 0, w.locked ? 0.55 : 1.0, 0, 0.37]);
    vals.addAll(g.uniforms);
    for (var k = 0; k < vals.length; k++) {
      s.setFloat(k, vals[k].toDouble());
    }
    canvas.save();
    canvas.translate((size.width - vw) / 2, 0);
    canvas.drawOval(Rect.fromCenter(center: Offset(vw / 2, vh * 0.96), width: vw * 0.95, height: vw * 0.22), Paint()
      ..color = const Color(0x66000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    canvas.drawRect(Rect.fromLTWH(0, 0, vw, vh), Paint()..shader = s);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ------------------------------------------------------------------ hero vials
/// Three hero vials for the title screen, drawn with the real game shader.
class HeroVials extends StatefulWidget {
  /// Vertical position of the floor the vials stand on, as a fraction of the height.
  final double floor;
  const HeroVials({super.key, this.floor = 0.85});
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
  Widget build(BuildContext context) => SizedBox.expand(child: CustomPaint(painter: _HeroPainter(_s, _t, widget.floor)));
}

class _HeroPainter extends CustomPainter {
  final List<ui.FragmentShader> s;
  final ValueNotifier<double> t;
  final double floor;
  _HeroPainter(this.s, this.t, this.floor) : super(repaint: t);

  static const _shapes = [0, 1, 3];
  static final Map<String, VialGeom> _geoms = {};
  static const _sets = [
    [3, 4, 1, 0],
    [2, 2, 2, 2],
    [6, 7, 5, 4],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final fy = size.height * floor;
    final vw = math.min(size.width / 4.6, fy / 3.7);
    final vh = vw * 3.3;
    final time = t.value;
    for (var i = 0; i < 3; i++) {
      final sh = s[i];
      final x = size.width / 2 + (i - 1) * vw * 1.3 - vw / 2;
      final bob = math.sin(time * 1.1 + i * 1.7) * 7;
      final lift = i == 1 ? -vh * 0.07 : 0.0;
      final y = fy - vh * 0.955 + bob + lift - 4;
      final tilt = (i - 1) * 0.10 + math.sin(time * 0.7 + i) * 0.03;
      final cols = _sets[i];
      final sealed = i == 1;
      final up = Offset(-math.sin(tilt), -math.cos(tilt));
      final g = _geoms.putIfAbsent('$i|${vw.round()}', () => VialGeom(vw, vh, kShapes[_shapes[i]]));
      final h4 = g.h4;

      // soft contact shadow on the "floor" (shrinks as the vial bobs up)
      final floorY = fy;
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
