import 'dart:math' as math;
import 'dart:typed_data';

/// Procedural sound design. Every effect and the music loop are synthesised here
/// at start-up and handed to the audio layer as in-memory WAV files.
class Synth {
  static const int rate = 32000;

  static Uint8List wav(Float32List s, {int sampleRate = rate}) {
    final n = s.length;
    final bytes = ByteData(44 + n * 2);
    void str(int o, String v) {
      for (var i = 0; i < v.length; i++) {
        bytes.setUint8(o + i, v.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    bytes.setUint32(4, 36 + n * 2, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little);
    bytes.setUint16(20, 1, Endian.little);
    bytes.setUint16(22, 1, Endian.little);
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(28, sampleRate * 2, Endian.little);
    bytes.setUint16(32, 2, Endian.little);
    bytes.setUint16(34, 16, Endian.little);
    str(36, 'data');
    bytes.setUint32(40, n * 2, Endian.little);
    for (var i = 0; i < n; i++) {
      final v = (s[i].clamp(-1.0, 1.0).toDouble() * 32767).round();
      bytes.setInt16(44 + i * 2, v, Endian.little);
    }
    return bytes.buffer.asUint8List();
  }

  static Float32List _buf(double seconds) => Float32List((seconds * rate).round());

  static void _normalize(Float32List s, double peak) {
    var m = 0.0;
    for (final v in s) {
      m = math.max(m, v.abs());
    }
    if (m < 1e-6) return;
    final k = peak / m;
    for (var i = 0; i < s.length; i++) {
      s[i] *= k;
    }
  }

  /// Glass "tink": inharmonic partials with fast decay.
  static Uint8List tink(double freq) {
    final s = _buf(0.45);
    const parts = [1.0, 2.76, 5.40, 8.93];
    const amps = [1.0, 0.5, 0.25, 0.12];
    for (var i = 0; i < s.length; i++) {
      final t = i / rate;
      var v = 0.0;
      for (var p = 0; p < parts.length; p++) {
        v += amps[p] * math.sin(2 * math.pi * freq * parts[p] * t) * math.exp(-t * (9.0 + p * 7.0));
      }
      s[i] = v * math.min(1.0, t * 800);
    }
    _normalize(s, 0.55);
    return wav(s);
  }

  /// Liquid pour: filtered noise bed + rising bubble "plips".
  static Uint8List pour(int seed) {
    final rnd = math.Random(seed);
    final s = _buf(0.75);
    var lp = 0.0;
    for (var i = 0; i < s.length; i++) {
      final t = i / rate;
      final env = math.min(1.0, t * 14) * math.exp(-math.max(0.0, t - 0.45) * 9);
      lp += (rnd.nextDouble() * 2 - 1 - lp) * 0.08;
      s[i] = lp * 0.55 * env;
    }
    for (var b = 0; b < 14; b++) {
      final start = rnd.nextDouble() * 0.6;
      final f0 = 380 + rnd.nextDouble() * 500;
      final len = 0.035 + rnd.nextDouble() * 0.05;
      final i0 = (start * rate).round();
      final n = (len * rate).round();
      var ph = 0.0;
      for (var k = 0; k < n && i0 + k < s.length; k++) {
        final u = k / n;
        final f = f0 * (1 + u * 1.4);
        ph += 2 * math.pi * f / rate;
        s[i0 + k] += math.sin(ph) * math.sin(math.pi * u) * 0.35;
      }
    }
    _normalize(s, 0.5);
    return wav(s);
  }

  static double _bell(double f, double t) {
    return math.sin(2 * math.pi * f * t) * math.exp(-t * 3.2) +
        0.45 * math.sin(2 * math.pi * f * 2.01 * t) * math.exp(-t * 5.0) +
        0.22 * math.sin(2 * math.pi * f * 3.98 * t) * math.exp(-t * 8.0) +
        0.10 * math.sin(2 * math.pi * f * 5.43 * t) * math.exp(-t * 12.0);
  }

  static double midi(double m) => 440.0 * math.pow(2, (m - 69) / 12).toDouble();

  /// Crystal chime arpeggio played when a vial is sealed. [root] in MIDI.
  static Uint8List chime(double root) {
    final s = _buf(1.6);
    const steps = [0, 4, 7, 12, 16];
    for (var n = 0; n < steps.length; n++) {
      final f = midi(root + steps[n]);
      final off = (n * 0.055 * rate).round();
      for (var i = off; i < s.length; i++) {
        final t = (i - off) / rate;
        s[i] += _bell(f, t) * (1.0 - n * 0.12) * math.min(1.0, t * 600);
      }
    }
    _echo(s, 0.16, 0.30);
    _normalize(s, 0.6);
    return wav(s);
  }

  /// Soft "nope" thunk.
  static Uint8List thunk() {
    final s = _buf(0.22);
    final rnd = math.Random(7);
    for (var i = 0; i < s.length; i++) {
      final t = i / rate;
      s[i] = math.sin(2 * math.pi * (150 - 60 * t) * t) * math.exp(-t * 22) + (rnd.nextDouble() - 0.5) * 0.25 * math.exp(-t * 90);
    }
    _normalize(s, 0.5);
    return wav(s);
  }

  /// UI tick.
  static Uint8List click() {
    final s = _buf(0.08);
    for (var i = 0; i < s.length; i++) {
      final t = i / rate;
      s[i] = math.sin(2 * math.pi * 1800 * t) * math.exp(-t * 70) + 0.4 * math.sin(2 * math.pi * 900 * t) * math.exp(-t * 50);
    }
    _normalize(s, 0.35);
    return wav(s);
  }

  /// Mystery layer revealed: shimmering upward sweep.
  static Uint8List reveal() {
    final s = _buf(0.7);
    final rnd = math.Random(3);
    var ph = 0.0;
    var lp = 0.0;
    for (var i = 0; i < s.length; i++) {
      final t = i / rate;
      final f = 500 + 1600 * t;
      ph += 2 * math.pi * f / rate;
      lp += (rnd.nextDouble() * 2 - 1 - lp) * (0.05 + t * 0.4);
      final env = math.sin(math.pi * math.min(1.0, t / 0.7));
      s[i] = (math.sin(ph) * 0.35 + lp * 0.5) * env;
    }
    _echo(s, 0.09, 0.35);
    _normalize(s, 0.4);
    return wav(s);
  }

  /// Level complete fanfare: rising arpeggio + sustained chord + sparkle.
  static Uint8List fanfare() {
    final s = _buf(3.2);
    const notes = [72, 76, 79, 84, 88, 91];
    for (var n = 0; n < notes.length; n++) {
      final f = midi(notes[n].toDouble());
      final off = (n * 0.085 * rate).round();
      for (var i = off; i < s.length; i++) {
        final t = (i - off) / rate;
        s[i] += _bell(f, t) * 0.8 * math.min(1.0, t * 500);
      }
    }
    const chord = [60, 64, 67, 71, 74];
    for (final c in chord) {
      final f = midi(c.toDouble());
      for (var i = 0; i < s.length; i++) {
        final t = i / rate;
        final env = math.min(1.0, t * 3) * math.exp(-t * 0.9);
        s[i] += (math.sin(2 * math.pi * f * t) + 0.3 * math.sin(2 * math.pi * f * 2 * t)) * env * 0.16;
      }
    }
    final rnd = math.Random(11);
    for (var k = 0; k < 40; k++) {
      final off = ((0.3 + rnd.nextDouble() * 2.0) * rate).round();
      final f = midi(84 + rnd.nextInt(24).toDouble());
      for (var i = 0; i < (0.25 * rate) && off + i < s.length; i++) {
        final t = i / rate;
        s[off + i] += math.sin(2 * math.pi * f * t) * math.exp(-t * 25) * 0.12;
      }
    }
    _echo(s, 0.21, 0.35);
    _normalize(s, 0.7);
    return wav(s);
  }

  static void _echo(Float32List s, double delay, double fb) {
    final d = (delay * rate).round();
    for (var i = d; i < s.length; i++) {
      s[i] += s[i - d] * fb;
    }
  }

  /// Seamless 24 s ambient loop: warm pad chords + a sparse celesta line.
  /// Uses a sine wavetable so it builds in a few tens of milliseconds.
  static Uint8List music(int _) {
    const r = 16000;
    const seconds = 24.0;
    final n = (seconds * r).round();
    final s = Float32List(n);
    const tableSize = 4096;
    final table = Float32List(tableSize);
    for (var i = 0; i < tableSize; i++) {
      table[i] = math.sin(2 * math.pi * i / tableSize);
    }
    double sn(double phase) => table[((phase - phase.floorToDouble()) * tableSize).toInt() & (tableSize - 1)];
    // Cmaj9 -> Am9 -> Fmaj9 -> G6sus, 6 s each, crossfaded around the loop
    const chords = [
      [48, 55, 59, 62, 64],
      [45, 52, 55, 59, 64],
      [41, 48, 52, 55, 57],
      [43, 50, 55, 57, 62],
    ];
    const seg = seconds / 4;
    for (var c = 0; c < chords.length; c++) {
      for (final note in chords[c]) {
        final f = 440.0 * math.pow(2, (note - 69) / 12);
        const det = 1.0035;
        for (var i = 0; i < n; i++) {
          final t = i / r;
          var dt = (t - (c * seg + seg / 2)).abs();
          dt = math.min(dt, seconds - dt);
          final env = math.max(0.0, 1.0 - math.max(0.0, dt - seg * 0.35) / (seg * 0.35));
          if (env <= 0) continue;
          final e = env * env * (3 - 2 * env);
          final trem = 0.85 + 0.15 * sn(0.11 * t + note * 0.1);
          final v = sn(f * t) + sn(f * det * t) * 0.8 + 0.25 * sn(f * 2.0 * t);
          s[i] += v * e * trem * 0.05;
        }
      }
    }
    final rnd = math.Random(2024);
    const scale = [72, 74, 76, 79, 81, 84, 86, 88];
    for (var beat = 0; beat < 24; beat++) {
      if (rnd.nextDouble() < 0.45) continue;
      final note = scale[rnd.nextInt(scale.length)];
      final f = 440.0 * math.pow(2, (note - 69) / 12);
      final off = (beat * 1.0 * r + rnd.nextInt(3) * 0.25 * r).round();
      final len = (1.8 * r).round();
      for (var k = 0; k < len; k++) {
        final idx = (off + k) % n;
        final t = k / r;
        final v = sn(f * t) * math.exp(-t * 2.6) + 0.3 * sn(f * 3.0 * t) * math.exp(-t * 6);
        s[idx] += v * 0.08 * math.min(1.0, t * 300);
      }
    }
    final d = (0.375 * r).round();
    for (var pass = 0; pass < 2; pass++) {
      for (var i = 0; i < n; i++) {
        s[i] += s[(i - d + n) % n] * 0.22;
      }
    }
    _normalize(s, 0.55);
    return wav(s, sampleRate: r);
  }
}
