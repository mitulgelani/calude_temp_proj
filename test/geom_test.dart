import 'package:flutter_test/flutter_test.dart';
import 'package:lumora/game/vial_geom.dart';

void main() {
  test('every vessel shape pours later when it holds less', () {
    for (final s in kShapes) {
      final g = VialGeom(70, 231, s);
      final full = g.spillAngle(4, 1), one = g.spillAngle(1, 1);
      expect(full > 0 && full < one, isTrue, reason: '${s.name}: $full vs $one');
      expect(g.h4 > 0, isTrue, reason: s.name);
    }
  });

  test('worlds cycle through the vessel shapes', () {
    expect(shapeForLevel(1).name, 'Test tube');
    expect(shapeForLevel(26).name, 'Potion bottle');
    expect(shapeForLevel(101).name, 'Test tube');
  });
}
