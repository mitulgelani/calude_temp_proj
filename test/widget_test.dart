import 'package:flutter_test/flutter_test.dart';
import 'package:lumora/core/palette.dart';

void main() {
  test('chapters cycle with 25 levels each', () {
    expect(chapterFor(1).name, 'Moonwell');
    expect(chapterFor(26).name, 'Ember Sanctum');
    expect(kLiquids.length, 12);
  });
}
