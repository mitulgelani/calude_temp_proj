import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'calc_engine.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const CalculatorApp());
}

// ───────────────────────── Look & feel ─────────────────────────

const kAccent = Color(0xFFFF8A3D);
const kAccentGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFFB547), Color(0xFFFF6A3D)],
);
const kTabular = [FontFeature.tabularFigures()];

class Palette {
  const Palette({
    required this.isDark,
    required this.bgTop,
    required this.bgBottom,
    required this.numKeyTop,
    required this.numKey,
    required this.fnKey,
    required this.fnText,
    required this.border,
    required this.text,
    required this.subText,
    required this.opKey,
    required this.sheet,
  });

  final bool isDark;
  final Color bgTop, bgBottom, numKeyTop, numKey, fnKey, fnText;
  final Color border, text, subText, opKey, sheet;

  static const dark = Palette(
    isDark: true,
    bgTop: Color(0xFF17171F),
    bgBottom: Color(0xFF09090C),
    numKeyTop: Color(0xFF24242E),
    numKey: Color(0xFF1A1A22),
    fnKey: Color(0xFF2D2D39),
    fnText: Color(0xFFD9D9E3),
    border: Color(0x14FFFFFF),
    text: Color(0xFFF6F6F8),
    subText: Color(0xFF8B8B99),
    opKey: Color(0x24FF8A3D),
    sheet: Color(0xFF14141B),
  );

  static const light = Palette(
    isDark: false,
    bgTop: Color(0xFFFCFCFE),
    bgBottom: Color(0xFFECECF1),
    numKeyTop: Color(0xFFFFFFFF),
    numKey: Color(0xFFF9F9FB),
    fnKey: Color(0xFFE2E2E9),
    fnText: Color(0xFF3A3A46),
    border: Color(0x0D000000),
    text: Color(0xFF14141A),
    subText: Color(0xFF8A8A96),
    opKey: Color(0x1CFF7A3D),
    sheet: Color(0xFFFFFFFF),
  );
}

// ───────────────────────── App ─────────────────────────

class CalculatorApp extends StatefulWidget {
  const CalculatorApp({super.key});

  @override
  State<CalculatorApp> createState() => _CalculatorAppState();
}

class _CalculatorAppState extends State<CalculatorApp> {
  late bool _dark =
      WidgetsBinding.instance.platformDispatcher.platformBrightness != Brightness.light;

  @override
  Widget build(BuildContext context) {
    final brightness = _dark ? Brightness.dark : Brightness.light;
    return MaterialApp(
      title: 'Calculator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: kAccent, brightness: brightness),
        splashFactory: NoSplash.splashFactory,
      ),
      home: CalculatorScreen(
        palette: _dark ? Palette.dark : Palette.light,
        onToggleTheme: () => setState(() => _dark = !_dark),
      ),
    );
  }
}

// ───────────────────────── Screen ─────────────────────────

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key, required this.palette, required this.onToggleTheme});

  final Palette palette;
  final VoidCallback onToggleTheme;

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final _engine = CalcEngine();

  void _do(VoidCallback action) {
    HapticFeedback.lightImpact();
    setState(action);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: p.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: p.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: p.isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: p.bgBottom,
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [p.bgTop, p.bgBottom],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(builder: (context, c) {
              const hPad = 20.0;
              const gap = 14.0;
              final byWidth = (c.maxWidth - hPad * 2 - gap * 3) / 4;
              final byHeight = (c.maxHeight * 0.58 - gap * 4) / 5;
              final keySize = byWidth < byHeight ? byWidth : byHeight;
              return Column(
                children: [
                  _topBar(p),
                  Expanded(child: _display(p)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(hPad, 8, hPad, 20),
                    child: SizedBox(
                      width: keySize * 4 + gap * 3,
                      child: _keypad(p, keySize, gap),
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }

  // ── Top bar ──
  Widget _topBar(Palette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          _RoundIcon(palette: p, icon: Icons.history_rounded, tooltip: 'History', onTap: _openHistory),
          const Spacer(),
          _RoundIcon(
            palette: p,
            icon: p.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            tooltip: p.isDark ? 'Light mode' : 'Dark mode',
            onTap: () {
              HapticFeedback.selectionClick();
              widget.onToggleTheme();
            },
          ),
        ],
      ),
    );
  }

  // ── Display ──
  Widget _display(Palette p) {
    final e = _engine;
    final hasError = e.error != null;
    String secondary;
    String primary;
    if (hasError) {
      secondary = prettyExpr(e.expr);
      primary = e.error!;
    } else if (e.justEvaluated) {
      secondary = prettyExpr(e.lastExpression);
      primary = prettyExpr(e.expr);
    } else {
      secondary = '';
      primary = e.expr.isEmpty ? '0' : prettyExpr(e.expr);
    }
    final preview = e.preview;
    final len = primary.length;
    final size = hasError
        ? 40.0
        : len <= 7
            ? 80.0
            : len <= 10
                ? 68.0
                : len <= 14
                    ? 54.0
                    : 44.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Swipe left/right on the display to delete the last character.
      onHorizontalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0).abs() > 150) _do(e.backspace);
      },
      onLongPress: () {
        final text = e.justEvaluated ? e.expr : e.preview;
        if (text.isEmpty) return;
        Clipboard.setData(ClipboardData(text: text.replaceAll('−', '-')));
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: const Text('Copied'),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(milliseconds: 1200),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ));
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 8),
        // Bottom-anchored and clipped, so short screens never overflow.
        child: SingleChildScrollView(
          reverse: true,
          physics: const NeverScrollableScrollPhysics(),
          child: SizedBox(
            width: double.infinity,
            child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _scrollLine(Text(
              secondary.isEmpty ? ' ' : secondary,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(fontSize: 24, color: p.subText, fontFeatures: kTabular),
            )),
            const SizedBox(height: 6),
            _fitOrScroll(len, AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: size,
                fontWeight: FontWeight.w300,
                letterSpacing: hasError ? 0 : -1.5,
                height: 1.1,
                color: hasError ? const Color(0xFFFF5A5F) : p.text,
                fontFeatures: kTabular,
              ),
              child: Text(primary, maxLines: 1, softWrap: false),
            )),
            const SizedBox(height: 6),
            AnimatedOpacity(
              opacity: preview.isEmpty ? 0 : 1,
              duration: const Duration(milliseconds: 150),
              child: _scrollLine(Text(
                preview.isEmpty ? ' ' : '= ${prettyExpr(preview)}',
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(fontSize: 28, color: kAccent, fontFeatures: kTabular),
              )),
            ),
          ],
            ),
          ),
        ),
      ),
    );
  }

  // Short/medium lines shrink to fit; very long ones scroll horizontally.
  Widget _fitOrScroll(int len, Widget child) => len <= 22
      ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: child)
      : _scrollLine(child);

  Widget _scrollLine(Widget child) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        physics: const BouncingScrollPhysics(),
        child: child,
      );

  // ── Keypad ──
  Widget _keypad(Palette p, double size, double gap) {
    final e = _engine;
    final active = e.activeOperator;

    Widget digitKey(String d) => CalcKey(
          palette: p, size: size, kind: KeyKind.number, label: d,
          onTap: () => _do(() => e.digit(d)),
        );
    Widget opKey(String o) => CalcKey(
          palette: p, size: size, kind: KeyKind.operator, label: o, active: active == o,
          onTap: () => _do(() => e.op(o)),
        );

    final rows = <List<Widget>>[
      [
        CalcKey(palette: p, size: size, kind: KeyKind.function, label: 'AC', onTap: () => _do(e.clear)),
        CalcKey(
          palette: p, size: size, kind: KeyKind.function, icon: Icons.backspace_outlined,
          semantic: 'Delete', onTap: () => _do(e.backspace), onLongPress: () => _do(e.clear),
        ),
        CalcKey(palette: p, size: size, kind: KeyKind.function, label: '%', onTap: () => _do(e.percent)),
        opKey('÷'),
      ],
      [digitKey('7'), digitKey('8'), digitKey('9'), opKey('×')],
      [digitKey('4'), digitKey('5'), digitKey('6'), opKey('−')],
      [digitKey('1'), digitKey('2'), digitKey('3'), opKey('+')],
      [
        CalcKey(palette: p, size: size, kind: KeyKind.number, label: '±', semantic: 'Plus minus', onTap: () => _do(e.toggleSign)),
        digitKey('0'),
        CalcKey(palette: p, size: size, kind: KeyKind.number, label: '.', semantic: 'Decimal point', onTap: () => _do(e.dot)),
        CalcKey(palette: p, size: size, kind: KeyKind.equals, label: '=', semantic: 'Equals', onTap: () => _do(e.equals)),
      ],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) SizedBox(height: gap),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: rows[r]),
        ],
      ],
    );
  }

  // ── History sheet ──
  void _openHistory() {
    HapticFeedback.selectionClick();
    final p = widget.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.sheet,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final h = _engine.history;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(color: p.subText.withAlpha(90), borderRadius: BorderRadius.circular(2)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 14, 12, 6),
                  child: Row(children: [
                    Text('History', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: p.text)),
                    const Spacer(),
                    if (h.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          setSheet(h.clear);
                          setState(() {});
                        },
                        child: const Text('Clear', style: TextStyle(color: kAccent, fontSize: 16)),
                      ),
                  ]),
                ),
                if (h.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Column(children: [
                      Icon(Icons.calculate_outlined, size: 40, color: p.subText.withAlpha(120)),
                      const SizedBox(height: 10),
                      Text('No calculations yet', style: TextStyle(color: p.subText, fontSize: 16)),
                    ]),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                      itemCount: h.length,
                      separatorBuilder: (_, __) => Divider(height: 1, indent: 12, endIndent: 12, color: p.border),
                      itemBuilder: (_, i) {
                        final item = h[i];
                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.pop(ctx);
                            _do(() => _engine.load(item));
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(prettyExpr(item.expression),
                                    textAlign: TextAlign.right,
                                    style: TextStyle(color: p.subText, fontSize: 16, fontFeatures: kTabular)),
                                const SizedBox(height: 4),
                                Text('= ${prettyExpr(item.result)}',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                        color: p.text, fontSize: 26, fontWeight: FontWeight.w300, fontFeatures: kTabular)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

// ───────────────────────── Widgets ─────────────────────────

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.palette, required this.icon, required this.onTap, required this.tooltip});

  final Palette palette;
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.isDark ? const Color(0xFF1D1D26) : Colors.white,
            border: Border.all(color: palette.border),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (child, anim) => RotationTransition(
              turns: Tween(begin: 0.75, end: 1.0).animate(anim),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: Icon(icon, key: ValueKey(icon), size: 20, color: palette.subText),
          ),
        ),
      ),
    );
  }
}

enum KeyKind { number, function, operator, equals }

class CalcKey extends StatefulWidget {
  const CalcKey({
    super.key,
    required this.palette,
    required this.size,
    required this.kind,
    required this.onTap,
    this.label = '',
    this.icon,
    this.semantic,
    this.onLongPress,
    this.active = false,
  });

  final Palette palette;
  final double size;
  final KeyKind kind;
  final VoidCallback onTap;
  final String label;
  final IconData? icon;
  final String? semantic;
  final VoidCallback? onLongPress;
  final bool active;

  @override
  State<CalcKey> createState() => _CalcKeyState();
}

class _CalcKeyState extends State<CalcKey> {
  bool _down = false;

  void _setDown(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final s = widget.size;
    final radius = BorderRadius.circular(s * 0.34);
    final isOp = widget.kind == KeyKind.operator || widget.kind == KeyKind.equals;
    final filled = widget.kind == KeyKind.equals || widget.active;

    Color fg;
    BoxDecoration deco;
    if (widget.kind == KeyKind.number) {
      fg = p.text;
      deco = BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _down ? [p.numKey, p.numKey] : [p.numKeyTop, p.numKey],
        ),
        border: Border.all(color: p.border),
        boxShadow: p.isDark
            ? null
            : const [BoxShadow(color: Color(0x0F000000), blurRadius: 14, offset: Offset(0, 5))],
      );
    } else if (widget.kind == KeyKind.function) {
      fg = p.fnText;
      deco = BoxDecoration(borderRadius: radius, color: p.fnKey, border: Border.all(color: p.border));
    } else if (filled) {
      fg = Colors.white;
      deco = BoxDecoration(
        borderRadius: radius,
        gradient: kAccentGradient,
        boxShadow: [
          BoxShadow(
            color: const Color(0x55FF6A3D),
            blurRadius: _down ? 8 : 22,
            offset: Offset(0, _down ? 3 : 8),
          ),
        ],
      );
    } else {
      fg = kAccent;
      deco = BoxDecoration(
        borderRadius: radius,
        color: p.opKey,
        border: Border.all(color: const Color(0x2EFF8A3D)),
      );
    }

    final Widget content = widget.icon != null
        ? Icon(widget.icon, color: fg, size: s * 0.3)
        : Text(
            widget.label,
            style: TextStyle(
              color: fg,
              fontSize: isOp ? s * 0.42 : (widget.label.length > 1 ? s * 0.27 : s * 0.36),
              fontWeight: isOp ? FontWeight.w300 : FontWeight.w400,
              height: 1,
            ),
          );

    return Semantics(
      button: true,
      label: widget.semantic ?? widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setDown(true),
        onTapUp: (_) => _setDown(false),
        onTapCancel: () => _setDown(false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down ? 0.92 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: s,
            height: s,
            alignment: Alignment.center,
            decoration: deco,
            child: content,
          ),
        ),
      ),
    );
  }
}
