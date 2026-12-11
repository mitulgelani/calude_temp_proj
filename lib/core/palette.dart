import 'dart:ui';

/// The 12 liquids. Ordered so early levels use the most distinct hues.
class Liquid {
  final String name;
  final double r, g, b;
  final String symbol; // colour-blind helper glyph
  const Liquid(this.name, this.r, this.g, this.b, this.symbol);
  Color get color => Color.fromARGB(255, (r * 255).round(), (g * 255).round(), (b * 255).round());
}

const List<Liquid> kLiquids = [
  Liquid('Ruby', 0.93, 0.16, 0.27, '♥'),
  Liquid('Sapphire', 0.20, 0.42, 1.00, '●'),
  Liquid('Citrine', 1.00, 0.84, 0.20, '★'),
  Liquid('Emerald', 0.10, 0.80, 0.45, '♣'),
  Liquid('Amethyst', 0.62, 0.30, 1.00, '♦'),
  Liquid('Amber', 1.00, 0.52, 0.10, '▲'),
  Liquid('Aqua', 0.18, 0.86, 0.95, '■'),
  Liquid('Rose', 1.00, 0.38, 0.70, '✿'),
  Liquid('Lime', 0.60, 0.92, 0.20, '✚'),
  Liquid('Pearl', 0.92, 0.92, 0.98, '○'),
  Liquid('Copper', 0.66, 0.36, 0.20, '◆'),
  Liquid('Slate', 0.50, 0.56, 0.68, '✕'),
];

/// A visual world. Levels are grouped into chapters of 25.
class Chapter {
  final String name;
  final List<double> top, bottom, accent, accent2;
  const Chapter(this.name, this.top, this.bottom, this.accent, this.accent2);
  Color get accentColor => Color.fromARGB(255, (accent[0] * 255).round(), (accent[1] * 255).round(), (accent[2] * 255).round());
  Color get accent2Color => Color.fromARGB(255, (accent2[0] * 255).round(), (accent2[1] * 255).round(), (accent2[2] * 255).round());
  Color get bottomColor => Color.fromARGB(255, (bottom[0] * 255).round(), (bottom[1] * 255).round(), (bottom[2] * 255).round());
}

const List<List<List<double>>> _themes = [
  // top, bottom, accent (aurora), accent2
  [[0.03, 0.02, 0.10], [0.10, 0.05, 0.22], [0.30, 0.55, 1.00], [0.65, 0.30, 1.00]], // indigo moon
  [[0.06, 0.015, 0.03], [0.20, 0.06, 0.07], [1.00, 0.45, 0.20], [1.00, 0.25, 0.45]], // ember
  [[0.01, 0.04, 0.07], [0.03, 0.12, 0.16], [0.20, 1.00, 0.65], [0.25, 0.55, 1.00]], // aurora
  [[0.01, 0.03, 0.09], [0.02, 0.10, 0.22], [0.10, 0.80, 1.00], [1.00, 0.45, 0.55]], // abyss
  [[0.05, 0.01, 0.07], [0.18, 0.04, 0.18], [1.00, 0.35, 0.75], [0.55, 0.35, 1.00]], // rose nebula
  [[0.02, 0.02, 0.03], [0.09, 0.07, 0.05], [1.00, 0.78, 0.35], [0.60, 0.45, 1.00]], // gilded void
  [[0.01, 0.05, 0.05], [0.04, 0.14, 0.10], [0.55, 1.00, 0.40], [0.10, 0.75, 0.90]], // verdant
  [[0.04, 0.03, 0.08], [0.14, 0.09, 0.20], [0.85, 0.60, 1.00], [0.30, 0.85, 1.00]], // opal
];

const List<String> _chapterNames = [
  'Moonwell', 'Ember Sanctum', 'Aurora Reach', 'Coral Abyss', 'Rose Nebula', 'Gilded Void', 'Verdant Hollow', 'Opal Spire',
  'Starfall Basin', 'Crimson Observatory', 'Polar Lanterns', 'Tidal Cathedral', 'Velvet Eclipse', 'Sunken Treasury', 'Emerald Cascade', 'Prism Throne',
];

const int kLevelsPerChapter = 25;

Chapter chapterFor(int level) {
  final c = ((level - 1) ~/ kLevelsPerChapter);
  final th = _themes[c % _themes.length];
  return Chapter(_chapterNames[c % _chapterNames.length], th[0], th[1], th[2], th[3]);
}

int chapterIndexFor(int level) => (level - 1) ~/ kLevelsPerChapter;
