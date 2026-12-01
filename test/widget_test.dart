import 'package:flutter_test/flutter_test.dart';
import 'package:premium_calculator/calc_engine.dart';

CalcEngine run(String keys) {
  final e = CalcEngine();
  for (final k in keys.split('')) {
    switch (k) {
      case '+' || '−' || '×' || '÷':
        e.op(k);
      case '%':
        e.percent();
      case '.':
        e.dot();
      case '=':
        e.equals();
      case '±':
        e.toggleSign();
      case '<':
        e.backspace();
      default:
        e.digit(k);
    }
  }
  return e;
}

void main() {
  test('basic arithmetic & precedence', () {
    expect(run('2+3×4=').expr, '14');
    expect(run('10÷4=').expr, '2.5');
    expect(run('7−10=').expr, '−3');
  });
  test('float noise is removed', () {
    expect(run('0.1+0.2=').expr, '0.3');
  });
  test('percent behaves like a phone calculator', () {
    expect(run('200+10%=').expr, '220');
    expect(run('200−10%=').expr, '180');
    expect(run('50%=').expr, '0.5');
    expect(run('200×10%=').expr, '20');
  });
  test('divide by zero', () {
    expect(run('5÷0=').error, "Can't divide by 0");
  });
  test('operator replacement and unary minus', () {
    expect(run('5+×3=').expr, '15');
    expect(run('5×−3=').expr, '−15');
    expect(run('5±=').expr, '−5');
    expect(run('5−3±=').expr, '8');
  });
  test('chaining from a result', () {
    expect(run('2+2=×5=').expr, '20');
    expect(run('2+2=7').expr, '7');
  });
  test('leading zero and decimal rules', () {
    expect(run('007').expr, '7');
    expect(run('.5').expr, '0.5');
    expect(run('1..2').expr, '1.2');
  });
  test('live preview and pretty print', () {
    expect(run('1250+30').preview, '1280');
    expect(prettyExpr('1250000+30%'), '1,250,000 + 30%');
    expect(prettyExpr('−5×−3'), '−5 × −3');
  });
  test('history is recorded', () {
    final e = run('2+2=3×3=');
    expect(e.history.length, 2);
    expect(e.history.first.result, '9');
  });
}
