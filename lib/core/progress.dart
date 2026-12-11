import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Saved player state: progress, stars, currency, settings.
class Progress extends ChangeNotifier {
  static final Progress instance = Progress._();
  Progress._();

  late SharedPreferences _p;

  int unlocked = 1; // highest playable level
  int lumens = 120; // soft currency
  final Map<int, int> stars = {};
  bool sound = true, music = true, haptics = true, symbols = false, highQuality = true;
  bool seenTutorial = false;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    unlocked = _p.getInt('unlocked') ?? 1;
    lumens = _p.getInt('lumens') ?? 120;
    sound = _p.getBool('sound') ?? true;
    music = _p.getBool('music') ?? true;
    haptics = _p.getBool('haptics') ?? true;
    symbols = _p.getBool('symbols') ?? false;
    highQuality = _p.getBool('hq') ?? true;
    seenTutorial = _p.getBool('tut') ?? false;
    final s = _p.getString('stars') ?? '';
    stars.clear();
    for (final part in s.split(',')) {
      final kv = part.split(':');
      if (kv.length == 2) {
        final k = int.tryParse(kv[0]), v = int.tryParse(kv[1]);
        if (k != null && v != null) stars[k] = v;
      }
    }
  }

  int get totalStars => stars.values.fold(0, (a, b) => a + b);

  Future<void> _save() async {
    await _p.setInt('unlocked', unlocked);
    await _p.setInt('lumens', lumens);
    await _p.setBool('sound', sound);
    await _p.setBool('music', music);
    await _p.setBool('haptics', haptics);
    await _p.setBool('symbols', symbols);
    await _p.setBool('hq', highQuality);
    await _p.setBool('tut', seenTutorial);
    await _p.setString('stars', stars.entries.map((e) => '${e.key}:${e.value}').join(','));
  }

  /// Records a win. Returns lumens earned.
  int completeLevel(int level, int starCount, {required bool hard, required int maxLevel}) {
    final prev = stars[level] ?? 0;
    if (starCount > prev) stars[level] = starCount;
    if (level >= unlocked && level < maxLevel) unlocked = level + 1;
    var reward = 10 + 5 * (starCount - 1);
    if (hard) reward *= 2;
    if (prev > 0) reward = (reward / 3).ceil(); // replays pay less
    lumens += reward;
    _save();
    notifyListeners();
    return reward;
  }

  bool spend(int amount) {
    if (lumens < amount) return false;
    lumens -= amount;
    _save();
    notifyListeners();
    return true;
  }

  void setFlag(String name, bool v) {
    switch (name) {
      case 'sound':
        sound = v;
        break;
      case 'music':
        music = v;
        break;
      case 'haptics':
        haptics = v;
        break;
      case 'symbols':
        symbols = v;
        break;
      case 'hq':
        highQuality = v;
        break;
      case 'tut':
        seenTutorial = v;
        break;
    }
    _save();
    notifyListeners();
  }

  Future<void> reset() async {
    unlocked = 1;
    lumens = 120;
    stars.clear();
    seenTutorial = false;
    await _save();
    notifyListeners();
  }
}
