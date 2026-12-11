import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'progress.dart';
import 'synth.dart';

/// Sound + haptics front-end. All audio is synthesised in [Synth]; nothing is loaded from files.
class Audio {
  static final Map<String, Uint8List> _fx = {};
  static final List<AudioPlayer> _pool = [];
  static int _next = 0;
  static AudioPlayer? _music;
  static Uint8List? _musicBytes;
  static bool _ready = false;
  static bool _musicStarted = false;

  static Future<void> init() async {
    try {
      await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
    } catch (_) {}
    // short effects are cheap; build them now
    const notes = [76, 79, 81, 83, 84, 86, 88, 91, 93, 95, 96, 98];
    for (var i = 0; i < notes.length; i++) {
      _fx['tink$i'] = Synth.tink(Synth.midi(notes[i].toDouble()));
      _fx['chime$i'] = Synth.chime(72.0 + [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26][i]);
    }
    for (var i = 0; i < 3; i++) {
      _fx['pour$i'] = Synth.pour(i * 17 + 5);
    }
    _fx['thunk'] = Synth.thunk();
    _fx['click'] = Synth.click();
    _fx['reveal'] = Synth.reveal();
    _fx['fanfare'] = Synth.fanfare();
    for (var i = 0; i < 6; i++) {
      final p = AudioPlayer();
      try {
        await p.setReleaseMode(ReleaseMode.stop);
      } catch (_) {}
      _pool.add(p);
    }
    _ready = true;
    // music takes longer: build it off the UI isolate where the platform allows
    unawaited(compute(Synth.music, 0).then((b) {
      _musicBytes = b;
      if (_wantMusic) _startMusic();
    }));
  }

  static bool _wantMusic = false;

  /// Browsers only allow audio after a user gesture; call on the first tap.
  static void unlock() {
    _wantMusic = true;
    if (_musicBytes != null) _startMusic();
  }

  static Future<void> _startMusic() async {
    if (_musicStarted || _musicBytes == null) return;
    if (!Progress.instance.music) return;
    _musicStarted = true;
    try {
      _music = AudioPlayer();
      await _music!.setReleaseMode(ReleaseMode.loop);
      await _music!.play(BytesSource(_musicBytes!), volume: 0.45);
    } catch (_) {
      _musicStarted = false;
    }
  }

  static Future<void> setMusic(bool on) async {
    if (on) {
      _wantMusic = true;
      if (_music != null) {
        try {
          await _music!.resume();
        } catch (_) {}
      } else {
        await _startMusic();
      }
    } else {
      try {
        await _music?.pause();
      } catch (_) {}
    }
  }

  static void _play(String key, {double volume = 1.0}) {
    if (!_ready || !Progress.instance.sound) return;
    final b = _fx[key];
    if (b == null) return;
    final p = _pool[_next];
    _next = (_next + 1) % _pool.length;
    p.stop().then((_) => p.play(BytesSource(b), volume: volume)).catchError((_) {});
  }

  static void select(int color) {
    _play('tink${color % 12}', volume: 0.7);
    _haptic(HapticFeedback.selectionClick);
  }

  static void pour() {
    _play('pour${DateTime.now().millisecond % 3}', volume: 0.8);
    _haptic(HapticFeedback.lightImpact);
  }

  static void seal(int color) {
    _play('chime${color % 12}', volume: 0.9);
    _haptic(HapticFeedback.mediumImpact);
  }

  static void invalid() {
    _play('thunk', volume: 0.8);
    _haptic(HapticFeedback.lightImpact);
  }

  static void reveal() => _play('reveal', volume: 0.7);
  static void click() => _play('click', volume: 0.6);

  static void win() {
    _play('fanfare', volume: 0.9);
    _haptic(HapticFeedback.heavyImpact);
  }

  static void _haptic(Future<void> Function() f) {
    if (Progress.instance.haptics) {
      f().catchError((_) {});
    }
  }
}
