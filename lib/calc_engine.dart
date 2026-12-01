/// Pure-Dart calculator engine. No Flutter imports, so it is unit-testable.
///
/// Internal expression uses these symbols: + − × ÷ %  (− is U+2212).
/// Results may contain an ASCII exponent like "1.2e+21" for huge/tiny values.
library;

class CalcError implements Exception {
  CalcError(this.message);
  final String message;
  @override
  String toString() => message;
}

class HistoryItem {
  const HistoryItem(this.expression, this.result);
  final String expression;
  final String result;
}

const String kOps = '+−×÷';
bool _isOp(String c) => c.isNotEmpty && kOps.contains(c);
bool _isDigit(String c) => c.isNotEmpty && '0123456789'.contains(c);

class CalcEngine {
  String expr = '';
  String lastExpression = '';
  bool justEvaluated = false;
  String? error;
  final List<HistoryItem> history = [];

  static const int maxDigits = 15;
  static const int maxHistory = 50;

  String get _last => expr.isEmpty ? '' : expr[expr.length - 1];

  /// Digits/dot at the end of the expression (the number being typed).
  String _currentNumber() {
    var i = expr.length;
    while (i > 0 && '0123456789.'.contains(expr[i - 1])) {
      i--;
    }
    return expr.substring(i);
  }

  void _startFreshIfNeeded() {
    if (justEvaluated || error != null) {
      expr = '';
      justEvaluated = false;
      error = null;
    }
  }

  /// Operator currently "armed" (for highlighting the key).
  String? get activeOperator {
    if (justEvaluated || error != null || expr.length < 2) return null;
    final l = _last;
    if (!_isOp(l)) return null;
    // A "−" right after another operator is a unary sign, not the armed op.
    if (l == '−' && _isOp(expr[expr.length - 2])) return expr[expr.length - 2];
    return l;
  }

  void digit(String d) {
    _startFreshIfNeeded();
    if (_last == '%') expr += '×';
    final n = _currentNumber();
    if (n == '0') {
      expr = expr.substring(0, expr.length - 1) + d;
      return;
    }
    if (n.replaceAll('.', '').length >= maxDigits) return;
    expr += d;
  }

  void dot() {
    _startFreshIfNeeded();
    if (_last == '%') expr += '×';
    final n = _currentNumber();
    if (n.contains('.')) return;
    if (n.isEmpty) expr += '0';
    expr += '.';
  }

  void op(String o) {
    error = null;
    justEvaluated = false;
    if (expr.isEmpty) {
      if (o == '−') expr = '−';
      return;
    }
    if (_last == '.') expr = expr.substring(0, expr.length - 1);
    if (_isOp(_last)) {
      if (expr.length == 1) {
        // Only a leading unary minus is present.
        if (o != '−') expr = '';
        return;
      }
      final prev = expr[expr.length - 2];
      if (_last == '−' && _isOp(prev)) {
        // "5×−" + o  →  "5o"
        expr = expr.substring(0, expr.length - 2) + o;
        return;
      }
      if (o == '−' && (_last == '×' || _last == '÷')) {
        expr += '−'; // allow 5×−3
        return;
      }
      expr = expr.substring(0, expr.length - 1) + o;
      return;
    }
    expr += o;
  }

  void percent() {
    error = null;
    justEvaluated = false;
    if (_last == '.') expr = expr.substring(0, expr.length - 1);
    if (_isDigit(_last)) expr += '%';
  }

  void toggleSign() {
    if (error != null) return;
    justEvaluated = false;
    final n = _currentNumber();
    if (n.isEmpty) {
      if (expr.isEmpty) {
        expr = '−';
      } else if (_last == '−' && (expr.length == 1 || _isOp(expr[expr.length - 2]))) {
        expr = expr.substring(0, expr.length - 1);
      } else if (_isOp(_last)) {
        expr += '−';
      }
      return;
    }
    final start = expr.length - n.length;
    final hasUnary =
        start > 0 && expr[start - 1] == '−' && (start == 1 || _isOp(expr[start - 2]));
    expr = hasUnary
        ? expr.substring(0, start - 1) + n
        : '${expr.substring(0, start)}−$n';
  }

  void backspace() {
    if (error != null) {
      error = null;
      return;
    }
    justEvaluated = false;
    if (expr.isNotEmpty) expr = expr.substring(0, expr.length - 1);
  }

  void clear() {
    expr = '';
    lastExpression = '';
    error = null;
    justEvaluated = false;
  }

  void load(HistoryItem item) {
    expr = item.result;
    lastExpression = item.expression;
    error = null;
    justEvaluated = true;
  }

  static String _trimTail(String e) {
    var s = e;
    while (s.isNotEmpty && (_isOp(s[s.length - 1]) || s[s.length - 1] == '.')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  /// Live result shown under the expression while typing ('' if none).
  String get preview {
    if (justEvaluated || error != null || expr.isEmpty) return '';
    final e = _trimTail(expr);
    if (e.isEmpty) return '';
    try {
      final r = formatResult(evaluate(e));
      return r == e ? '' : r;
    } catch (_) {
      return '';
    }
  }

  void equals() {
    if (justEvaluated || error != null) return;
    final e = _trimTail(expr);
    if (e.isEmpty) return;
    try {
      final r = formatResult(evaluate(e));
      if (r != e) {
        history.insert(0, HistoryItem(e, r));
        if (history.length > maxHistory) history.removeLast();
      }
      lastExpression = e;
      expr = r;
      justEvaluated = true;
    } on CalcError catch (err) {
      error = err.message;
    }
  }
}

// ───────────────────────── Evaluation ─────────────────────────

double evaluate(String s) => _Parser(s).parse();

/// Rounds away float noise (0.1+0.2) and returns an internal string.
String formatResult(double v) {
  if (v.isNaN || v.isInfinite) throw CalcError('Out of range');
  final rounded = double.parse(v.toStringAsPrecision(12));
  if (rounded == 0) return '0';
  var s = rounded.toString();
  if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
  if (s.startsWith('-')) s = '−${s.substring(1)}';
  return s;
}

class _Parser {
  _Parser(this.s);
  final String s;
  int i = 0;

  String? get _peek => i < s.length ? s[i] : null;

  double parse() {
    if (s.isEmpty) throw CalcError('Error');
    final v = _expr();
    if (i != s.length) throw CalcError('Error');
    return v;
  }

  // expr := term (('+' | '−') term)*
  // "a + b%" means a + (a × b/100), like a phone calculator.
  double _expr() {
    var (left, _) = _term();
    while (_peek == '+' || _peek == '−') {
      final o = s[i++];
      final (right, isPct) = _term();
      final r = isPct ? left * right : right;
      left = o == '+' ? left + r : left - r;
    }
    return left;
  }

  // term := factor (('×' | '÷') factor)*
  (double, bool) _term() {
    var (v, pct) = _factor();
    while (_peek == '×' || _peek == '÷') {
      final o = s[i++];
      final (r, _) = _factor();
      if (o == '×') {
        v *= r;
      } else {
        if (r == 0) throw CalcError("Can't divide by 0");
        v /= r;
      }
      pct = false;
    }
    return (v, pct);
  }

  // factor := '−' factor | number '%'?
  (double, bool) _factor() {
    if (_peek == '−') {
      i++;
      final (v, p) = _factor();
      return (-v, p);
    }
    final v = _number();
    if (_peek == '%') {
      i++;
      return (v / 100, true);
    }
    return (v, false);
  }

  double _number() {
    final start = i;
    while (i < s.length && '0123456789.'.contains(s[i])) {
      i++;
    }
    if (i < s.length && i > start && s[i] == 'e') {
      i++;
      if (i < s.length && (s[i] == '+' || s[i] == '-')) i++;
      while (i < s.length && _isDigit(s[i])) {
        i++;
      }
    }
    var str = s.substring(start, i);
    if (str.isEmpty) throw CalcError('Error');
    if (str.endsWith('.')) str = '${str}0';
    final v = double.tryParse(str);
    if (v == null) throw CalcError('Error');
    return v;
  }
}

// ───────────────────────── Display formatting ─────────────────────────

String _group(String digits) {
  final b = StringBuffer();
  for (var k = 0; k < digits.length; k++) {
    if (k > 0 && (digits.length - k) % 3 == 0) b.write(',');
    b.write(digits[k]);
  }
  return b.toString();
}

/// "1250+30%" → "1,250 + 30%"
String prettyExpr(String e) {
  final b = StringBuffer();
  var i = 0;
  while (i < e.length) {
    final c = e[i];
    if (_isDigit(c)) {
      var j = i;
      while (j < e.length && _isDigit(e[j])) {
        j++;
      }
      b.write(_group(e.substring(i, j)));
      i = j;
      if (i < e.length && e[i] == '.') {
        var k = i + 1;
        while (k < e.length && _isDigit(e[k])) {
          k++;
        }
        b.write(e.substring(i, k));
        i = k;
      }
      if (i < e.length && e[i] == 'e') {
        var k = i + 1;
        if (k < e.length && (e[k] == '+' || e[k] == '-')) k++;
        while (k < e.length && _isDigit(e[k])) {
          k++;
        }
        b.write(e.substring(i, k));
        i = k;
      }
      continue;
    }
    if (_isOp(c)) {
      final unary = c == '−' && (i == 0 || _isOp(e[i - 1]));
      b.write(unary ? '−' : ' $c ');
      i++;
      continue;
    }
    b.write(c);
    i++;
  }
  return b.toString();
}
