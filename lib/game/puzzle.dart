import 'dart:collection';

/// One unit of liquid. [hidden] units show as mystery ink until they reach the top.
class Unit {
  final int color;
  bool hidden;
  Unit(this.color, this.hidden);
  Unit copy() => Unit(color, hidden);
}

class MoveResult {
  final int from, to, count, color;
  final List<int> revealed; // vials whose new top unit was just revealed
  final bool completedTarget;
  MoveResult(this.from, this.to, this.count, this.color, this.revealed, this.completedTarget);
}

/// Pure game rules. No Flutter here, so it is easy to test and reason about.
class Puzzle {
  static const int cap = 4;
  final List<List<Unit>> vials;
  final List<List<List<Unit>>> _history = [];
  int moves = 0;

  Puzzle(this.vials);

  factory Puzzle.fromStrings(List<String> src) {
    final v = src.map((s) => s.split('').map((ch) {
          final lower = ch.toLowerCase();
          return Unit(lower.codeUnitAt(0) - 97, ch != lower);
        }).toList()).toList();
    final p = Puzzle(v);
    p._revealTops();
    return p;
  }

  int get length => vials.length;
  bool isEmpty(int i) => vials[i].isEmpty;
  bool isFull(int i) => vials[i].length >= cap;
  int? topColor(int i) => vials[i].isEmpty ? null : vials[i].last.color;

  /// Number of revealed, same-coloured units on top (what a pour moves).
  int topRun(int i) {
    final v = vials[i];
    if (v.isEmpty) return 0;
    final c = v.last.color;
    var n = 0;
    for (var k = v.length - 1; k >= 0; k--) {
      if (v[k].color != c || v[k].hidden) break;
      n++;
    }
    return n;
  }

  bool isSealed(int i) {
    final v = vials[i];
    return v.length == cap && v.every((u) => u.color == v.first.color && !u.hidden);
  }

  bool get isSolved {
    for (var i = 0; i < vials.length; i++) {
      if (vials[i].isNotEmpty && !isSealed(i)) return false;
    }
    return true;
  }

  bool canPour(int from, int to) {
    if (from == to) return false;
    if (vials[from].isEmpty || isSealed(from)) return false;
    if (isFull(to)) return false;
    final tc = topColor(to);
    return tc == null || tc == topColor(from);
  }

  int pourAmount(int from, int to) {
    final run = topRun(from);
    final space = cap - vials[to].length;
    return run < space ? run : space;
  }

  MoveResult pour(int from, int to) {
    _history.add(_snapshot());
    final n = pourAmount(from, to);
    final c = topColor(from)!;
    for (var k = 0; k < n; k++) {
      vials[to].add(vials[from].removeLast());
    }
    moves++;
    final revealed = _revealTops();
    return MoveResult(from, to, n, c, revealed, isSealed(to));
  }

  bool get canUndo => _history.isNotEmpty;

  void undo() {
    if (_history.isEmpty) return;
    final s = _history.removeLast();
    for (var i = 0; i < vials.length; i++) {
      vials[i]
        ..clear()
        ..addAll(i < s.length ? s[i] : const <Unit>[]);
    }
    // a vial added after the snapshot stays (empty) — extra vials are permanent
    moves = moves > 0 ? moves - 1 : 0;
  }

  void addEmptyVial() {
    vials.add(<Unit>[]);
    for (final h in _history) {
      h.add(<Unit>[]);
    }
  }

  List<int> _revealTops() {
    final out = <int>[];
    for (var i = 0; i < vials.length; i++) {
      final v = vials[i];
      if (v.isNotEmpty && v.last.hidden) {
        v.last.hidden = false;
        out.add(i);
      }
      // a full vial of one true colour is sorted, even if mystery ink sits under the top:
      // reveal it so the vial seals (otherwise the level could never be won)
      if (v.length == cap && v.every((u) => u.color == v.first.color) && v.any((u) => u.hidden)) {
        for (final u in v) {
          u.hidden = false;
        }
        if (!out.contains(i)) out.add(i);
      }
    }
    return out;
  }

  List<List<Unit>> _snapshot() => vials.map((v) => v.map((u) => u.copy()).toList()).toList();

  // ------------------------------------------------------------------ hints
  /// Next move of a short solution from the current position, or null.
  /// Weighted A* over full-information states with a node budget, so it stays fast.
  List<int>? hint({int budget = 25000}) {
    final start = vials.map((v) => v.map((u) => u.color).toList()).toList();
    if (_solved(start)) return null;
    final startKey = _key(start);
    final best = <String, int>{startKey: 0};
    final open = SplayTreeMap<double, List<_Node>>();
    void push(_Node n) => (open[n.f] ??= <_Node>[]).add(n);
    push(_Node(start, 0, _h(start) * 1.6, null, -1, -1));
    var expanded = 0;
    while (open.isNotEmpty && expanded < budget) {
      final fk = open.firstKey()!;
      final bucket = open[fk]!;
      final node = bucket.removeLast();
      if (bucket.isEmpty) open.remove(fk);
      expanded++;
      if (_solved(node.state)) {
        var n = node;
        while (n.parent != null && n.parent!.parent != null) {
          n = n.parent!;
        }
        return [n.from, n.to];
      }
      for (final m in _moves(node.state)) {
        final s2 = node.state.map((v) => List<int>.from(v)).toList();
        for (var k = 0; k < m[2]; k++) {
          s2[m[1]].add(s2[m[0]].removeLast());
        }
        final key = _key(s2);
        final g2 = node.g + 1;
        final prev = best[key];
        if (prev != null && prev <= g2) continue;
        best[key] = g2;
        push(_Node(s2, g2, g2 + 1.6 * _h(s2) + expanded * 1e-9, node, m[0], m[1]));
      }
    }
    // no full solution found inside the budget: suggest the most "productive" legal move
    final ms = _moves(start);
    if (ms.isEmpty) return null;
    ms.sort((a, b) => _h(_applied(start, b)).compareTo(_h(_applied(start, a))));
    final m = ms.last;
    return [m[0], m[1]];
  }

  /// True when no legal move remains and the puzzle is not solved.
  bool get isStuck {
    if (isSolved) return false;
    for (var a = 0; a < vials.length; a++) {
      for (var b = 0; b < vials.length; b++) {
        if (canPour(a, b)) {
          // pouring a whole uniform vial into an empty one changes nothing
          if (vials[b].isEmpty && topRun(a) == vials[a].length) continue;
          return false;
        }
      }
    }
    return true;
  }

  static List<List<int>> _applied(List<List<int>> s, List<int> m) {
    final s2 = s.map((v) => List<int>.from(v)).toList();
    for (var k = 0; k < m[2]; k++) {
      s2[m[1]].add(s2[m[0]].removeLast());
    }
    return s2;
  }

  static bool _solved(List<List<int>> s) {
    for (final v in s) {
      if (v.isEmpty) continue;
      if (v.length != cap) return false;
      for (final c in v) {
        if (c != v.first) return false;
      }
    }
    return true;
  }

  static String _key(List<List<int>> s) {
    final parts = s.map((v) => v.join(',')).toList()..sort();
    return parts.join('|');
  }

  static int _h(List<List<int>> s) {
    var frags = 0;
    final colors = <int>{};
    for (final v in s) {
      int? prev;
      for (final c in v) {
        if (c != prev) {
          frags++;
          colors.add(c);
        }
        prev = c;
      }
    }
    return frags - colors.length;
  }

  static List<List<int>> _moves(List<List<int>> s) {
    final out = <List<int>>[];
    for (var i = 0; i < s.length; i++) {
      final a = s[i];
      if (a.isEmpty) continue;
      if (a.length == cap && a.every((c) => c == a.first)) continue;
      final c = a.last;
      var run = 0;
      for (var k = a.length - 1; k >= 0 && a[k] == c; k--) {
        run++;
      }
      var usedEmpty = false;
      for (var j = 0; j < s.length; j++) {
        if (i == j) continue;
        final b = s[j];
        if (b.length >= cap) continue;
        if (b.isNotEmpty && b.last != c) continue;
        if (b.isEmpty) {
          if (run == a.length || usedEmpty) continue;
          usedEmpty = true;
        }
        final space = cap - b.length;
        out.add([i, j, run < space ? run : space]);
      }
    }
    return out;
  }
}

class _Node {
  final List<List<int>> state;
  final int g;
  final double f;
  final _Node? parent;
  final int from, to;
  _Node(this.state, this.g, this.f, this.parent, this.from, this.to);
}
