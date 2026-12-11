import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumora/game/puzzle.dart';

List<Map<String, dynamic>> _levels() {
  final data = jsonDecode(File('assets/levels.json').readAsStringSync()) as Map<String, dynamic>;
  return (data['levels'] as List).cast<Map<String, dynamic>>();
}

void main() {
  test('pour rules', () {
    final p = Puzzle.fromStrings(['aabb', 'bbaa', '']);
    expect(p.canPour(0, 2), isTrue);
    expect(p.canPour(0, 1), isFalse); // full
    final r = p.pour(0, 2);
    expect(r.count, 2);
    expect(p.vials[2].length, 2);
    expect(p.canPour(1, 0), isTrue); // a onto a
    p.pour(1, 0);
    expect(p.isSealed(0), isTrue);
    p.pour(1, 2);
    expect(p.isSolved, isTrue);
  });

  test('undo restores the previous state', () {
    final p = Puzzle.fromStrings(['aabb', 'bbaa', '']);
    p.pour(0, 2);
    p.undo();
    expect(p.vials.map((v) => v.length).toList(), [4, 4, 0]);
    expect(p.moves, 0);
  });

  test('mystery units reveal when they reach the top', () {
    final p = Puzzle.fromStrings(['aAbb', 'bbaa', '']);
    expect(p.vials[0][1].hidden, isTrue);
    expect(p.topRun(0), 2);
    p.pour(0, 2);
    expect(p.vials[0].last.hidden, isFalse);
  });

  test('a full vial of one colour seals even with mystery ink at the bottom', () {
    final p = Puzzle.fromStrings(['Aaa', 'a', '', '']);
    expect(p.canPour(1, 0), isTrue);
    final r = p.pour(1, 0);
    expect(r.revealed.contains(0), isTrue);
    expect(p.isSealed(0), isTrue);
    expect(p.isSolved, isTrue);
  });

  test('every level has 4 of each colour', () {
    for (final l in _levels()) {
      final counts = <String, int>{};
      for (final ch in (l['v'] as String).replaceAll('|', '').toLowerCase().split('')) {
        counts[ch] = (counts[ch] ?? 0) + 1;
      }
      expect(counts.values.every((c) => c == 4), isTrue, reason: 'level ${l['n']}');
    }
  });

  test('hint-driven play solves the first 40 levels', () {
    for (final l in _levels().take(40)) {
      final p = Puzzle.fromStrings((l['v'] as String).split('|'));
      var guard = 0;
      while (!p.isSolved && guard < 200) {
        final m = p.hint(budget: 40000);
        expect(m, isNotNull, reason: 'level ${l['n']} stuck after ${p.moves}');
        expect(p.canPour(m![0], m[1]), isTrue);
        p.pour(m[0], m[1]);
        guard++;
      }
      expect(p.isSolved, isTrue, reason: 'level ${l['n']}');
    }
  });
}
