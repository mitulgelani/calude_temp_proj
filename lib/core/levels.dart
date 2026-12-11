import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

/// One authored level, produced by tools/levelgen.mjs and verified solvable.
class LevelDef {
  final int number;
  final List<String> vials; // bottom -> top, 'a'..'l'; uppercase = mystery (hidden) unit
  final int par; // moves in a known short solution
  final bool hard;
  const LevelDef(this.number, this.vials, this.par, this.hard);

  int get colors => vials.fold<Set<String>>(<String>{}, (s, v) => s..addAll(v.toLowerCase().split(''))).length;
  int get hiddenCount => vials.fold<int>(0, (n, v) => n + v.split('').where((c) => c != c.toLowerCase()).length);
}

class LevelBook {
  static final List<LevelDef> levels = [];
  static int get count => levels.length;

  static Future<void> load() async {
    final raw = await rootBundle.loadString('assets/levels.json');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    levels
      ..clear()
      ..addAll((data['levels'] as List).map((e) {
        final m = e as Map<String, dynamic>;
        return LevelDef(
          m['n'] as int,
          (m['v'] as String).split('|'),
          m['par'] as int,
          (m['hard'] as int? ?? 0) == 1,
        );
      }));
  }

  static LevelDef get(int n) => levels[(n - 1).clamp(0, levels.length - 1).toInt()];
}
