// Renders the real app at phone resolution (1080x1920) for Play Store screenshots.
// Run: flutter test --update-goldens test/screenshot_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:premium_calculator/main.dart';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = File(p).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

Future<void> _setUp(WidgetTester tester, {required bool dark}) async {
  tester.view.physicalSize = const Size(1080, 2160);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 72, bottom: 48);
  tester.platformDispatcher.platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  await tester.pumpWidget(const CalculatorApp());
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, String keys) async {
  for (final k in keys.split('')) {
    await tester.tap(find.widgetWithText(CalcKey, k));
    await tester.pumpAndSettle();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  // Tests draw hard shadows by default; render real soft shadows for the store.
  debugDisableShadows = false;
  await tester.pump();
  await expectLater(find.byType(CalculatorApp), matchesGoldenFile('screenshots/$name.png'));
  debugDisableShadows = true;
}

void main() {
  setUpAll(() async {
    await _loadFont('Roboto', [
      'test/fonts/Roboto-300.ttf',
      'test/fonts/Roboto-400.ttf',
      'test/fonts/Roboto-600.ttf',
    ]);
    final root = Platform.environment['FLUTTER_ROOT'] ?? '';
    final icons = '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(icons).existsSync()) await _loadFont('MaterialIcons', [icons]);
  });

  testWidgets('01 live result (dark)', (tester) async {
    await _setUp(tester, dark: true);
    await _press(tester, '1250+30%');
    await _shot(tester, '01_live_result_dark');
  });

  testWidgets('02 answer (dark)', (tester) async {
    await _setUp(tester, dark: true);
    await _press(tester, '84.5×12=');
    await _shot(tester, '02_answer_dark');
  });

  testWidgets('03 light theme', (tester) async {
    await _setUp(tester, dark: false);
    await _press(tester, '2400÷8+75');
    await _shot(tester, '03_light');
  });

  testWidgets('04 history (dark)', (tester) async {
    await _setUp(tester, dark: true);
    await _press(tester, '1250+30%=');
    await _press(tester, '84.5×12=');
    await _press(tester, '2400÷8=');
    await _press(tester, '0.1+0.2=');
    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
    await _shot(tester, '04_history_dark');
  });
}
