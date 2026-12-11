import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import 'progress.dart';

/// Tuned vibration vocabulary. Each game event has one consistent feel, always
/// paired with a sound and a visual, and everything respects the Haptics toggle.
///
/// Uses the phone's vibration motor directly (with amplitude control where the
/// hardware supports it) because Flutter's HapticFeedback is faint or silent on
/// many Android phones.
class Haptics {
  static bool _has = false;
  static bool _amp = false;
  static bool _ready = false;

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      _has = await Vibration.hasVibrator();
      _amp = await Vibration.hasAmplitudeControl();
    } catch (_) {
      _has = false;
    }
    _ready = true;
  }

  static bool get _on => Progress.instance.haptics;

  static void _buzz(int ms, int amp, Future<void> Function() fallback) {
    if (!_on) return;
    if (!_ready || !_has) {
      fallback().catchError((_) {});
      return;
    }
    Vibration.vibrate(duration: ms, amplitude: _amp ? amp : -1).catchError((_) {});
  }

  static void _pattern(List<int> pattern, List<int> amps, Future<void> Function() fallback) {
    if (!_on) return;
    if (!_ready || !_has) {
      fallback().catchError((_) {});
      return;
    }
    Vibration.vibrate(pattern: pattern, intensities: _amp ? amps : const []).catchError((_) {});
  }

  /// Any UI button: a crisp, tiny tick.
  static void tap() => _buzz(12, 70, HapticFeedback.selectionClick);

  /// Picking up a vial.
  static void select() => _buzz(16, 110, HapticFeedback.selectionClick);

  /// Liquid starts to flow: a soft "glug glug glug".
  static void pour() => _pattern(const [0, 14, 70, 10, 70, 10, 70, 8], const [0, 120, 0, 70, 0, 60, 0, 45], HapticFeedback.lightImpact);

  /// A vial is complete: a satisfying thump with an echo.
  static void seal() => _pattern(const [0, 34, 46, 20], const [0, 220, 0, 110], HapticFeedback.mediumImpact);

  /// Illegal move: two short knocks.
  static void invalid() => _pattern(const [0, 22, 55, 22], const [0, 160, 0, 160], HapticFeedback.lightImpact);

  /// Mystery ink revealed.
  static void reveal() => _buzz(20, 90, HapticFeedback.selectionClick);

  /// Level solved: a rising triple pulse.
  static void win() => _pattern(const [0, 40, 70, 50, 70, 90], const [0, 140, 0, 200, 0, 255], HapticFeedback.heavyImpact);

  /// A reward gem landing in the counter.
  static void coin() => _buzz(9, 90, HapticFeedback.selectionClick);
}
