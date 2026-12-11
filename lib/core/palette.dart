import 'dart:ui';

/// The 12 liquids: a curated candy palette. Ordered so early levels use the most distinct hues.
class Liquid {
  final String name;
  final double r, g, b;
  final String symbol; // colour-blind helper glyph
  const Liquid(this.name, this.r, this.g, this.b, this.symbol);
  factory Liquid.hex(String name, int hex, String symbol) =>
      Liquid(name, ((hex >> 16) & 0xFF) / 255, ((hex >> 8) & 0xFF) / 255, (hex & 0xFF) / 255, symbol);
  Color get color => Color.fromARGB(255, (r * 255).round(), (g * 255).round(), (b * 255).round());
}

final List<Liquid> kLiquids = [
  Liquid.hex('Cherry', 0xFF3B5C, '♥'),
  Liquid.hex('Ocean', 0x2F7BFF, '●'),
  Liquid.hex('Mango', 0xFFC233, '★'),
  Liquid.hex('Mint', 0x1FD69A, '♣'),
  Liquid.hex('Grape', 0x9B5CFF, '♦'),
  Liquid.hex('Tangerine', 0xFF8A2B, '▲'),
  Liquid.hex('Lagoon', 0x19D3E6, '■'),
  Liquid.hex('Bubblegum', 0xFF6EC7, '✿'),
  Liquid.hex('Lime', 0xA6E22E, '✚'),
  Liquid.hex('Milk', 0xF4F0FF, '○'),
  Liquid.hex('Cocoa', 0xA0613F, '◆'),
  Liquid.hex('Steel', 0x8A94AD, '✕'),
];

List<double> _rgb(int hex) => [((hex >> 16) & 0xFF) / 255, ((hex >> 8) & 0xFF) / 255, (hex & 0xFF) / 255];
Color _col(List<double> c) => Color.fromARGB(255, (c[0] * 255).round(), (c[1] * 255).round(), (c[2] * 255).round());

/// A visual world. Levels are grouped into chapters of 25.
/// top = deep base, bottom = main field, accent = warm glow field, accent2 = secondary field.
class Chapter {
  final String name;
  final List<double> top, bottom, accent, accent2;
  const Chapter(this.name, this.top, this.bottom, this.accent, this.accent2);
  Color get baseColor => _col(top);
  Color get bottomColor => _col(bottom);
  Color get accentColor => _col(accent);
  Color get accent2Color => _col(accent2);
}

const List<List<int>> _themes = [
  [0x160E3F, 0x4A22C4, 0x2F6BFF, 0xC02CB0], // twilight grape
  [0x041F33, 0x0B7F95, 0x13C2A3, 0x2A55E0], // lagoon
  [0x2A0A2C, 0xC02A5E, 0xFF7A45, 0x7A2BC9], // sunset sorbet
  [0x06143D, 0x1446D8, 0x00B3D6, 0x5B3BE0], // deep sea
  [0x2B0B33, 0xB5307E, 0xFF7AA8, 0x6B2FD0], // rose quartz
  [0x2A1004, 0xB83A0C, 0xF5A31A, 0xC92E63], // golden hour
  [0x06231E, 0x0E8A63, 0x7BD14A, 0x0FA5A0], // matcha
  [0x0B1238, 0x3F4FE0, 0x5FE0F0, 0xA07CFF], // aurora ice
];

const List<String> _chapterNames = [
  'Moonwell', 'Lagoon', 'Sorbet Sky', 'Deep Blue', 'Rose Quartz', 'Golden Hour', 'Matcha Hills', 'Ice Aurora',
  'Starfall', 'Coral Bay', 'Polar Lights', 'Tidal Garden', 'Velvet Dusk', 'Sun Treasury', 'Jade Falls', 'Prism Peak',
];

const int kLevelsPerChapter = 25;

Chapter chapterFor(int level) {
  final c = ((level - 1) ~/ kLevelsPerChapter);
  final th = _themes[c % _themes.length];
  return Chapter(_chapterNames[c % _chapterNames.length], _rgb(th[0]), _rgb(th[1]), _rgb(th[2]), _rgb(th[3]));
}

int chapterIndexFor(int level) => (level - 1) ~/ kLevelsPerChapter;
