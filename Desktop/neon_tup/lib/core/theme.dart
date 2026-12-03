import 'package:flutter/material.dart';

/// Renge şeffaflık uygular (withOpacity yerine, tüm Flutter sürümlerinde uyarısız).
Color op(Color c, double o) => c.withAlpha((o.clamp(0.0, 1.0) * 255).round());

Color lighten(Color c, double amt) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + amt).clamp(0.0, 1.0)).toColor();
}

Color darken(Color c, double amt) => lighten(c, -amt);

const List<Color> _neonLiquids = [
  Color(0xFFFF3B5C), // 0 kırmızı
  Color(0xFFFF9F1C), // 1 turuncu
  Color(0xFFFFE600), // 2 sarı
  Color(0xFFA6FF00), // 3 limon yeşili
  Color(0xFF00E676), // 4 yeşil
  Color(0xFF00D9C0), // 5 turkuaz
  Color(0xFF00B8FF), // 6 gök mavisi
  Color(0xFF3D5AFE), // 7 mavi
  Color(0xFF9B5CFF), // 8 mor
  Color(0xFFE040FB), // 9 fuşya
  Color(0xFFFF6FB5), // 10 pembe
  Color(0xFFB5733A), // 11 kahve
  Color(0xFFF2F2F2), // 12 beyaz
  Color(0xFF78909C), // 13 gri
];

const List<Color> _deepLiquids = [
  Color(0xFFE53935),
  Color(0xFFFB8C00),
  Color(0xFFFDD835),
  Color(0xFF9CCC65),
  Color(0xFF00C853),
  Color(0xFF00ACC1),
  Color(0xFF29B6F6),
  Color(0xFF3F51B5),
  Color(0xFF8E24AA),
  Color(0xFFD81B60),
  Color(0xFFF48FB1),
  Color(0xFF8D6E63),
  Color(0xFFECEFF1),
  Color(0xFF546E7A),
];

class GameTheme {
  final String id;
  final String nameTr;
  final String nameEn;
  final int price;
  final List<Color> bg;
  final List<Color> liquids;
  final Color accent;
  final Color accent2;

  const GameTheme({
    required this.id,
    required this.nameTr,
    required this.nameEn,
    required this.price,
    required this.bg,
    required this.liquids,
    required this.accent,
    required this.accent2,
  });

  String name(String lang) => lang == 'tr' ? nameTr : nameEn;

  Color liquid(int i) => liquids[i % liquids.length];

  static const List<GameTheme> all = [
    GameTheme(
      id: 'neon',
      nameTr: 'Neon Gece',
      nameEn: 'Neon Night',
      price: 0,
      bg: [Color(0xFF0B0B2B), Color(0xFF1A1050), Color(0xFF2D1B69)],
      liquids: _neonLiquids,
      accent: Color(0xFF00E5FF),
      accent2: Color(0xFFFF2D95),
    ),
    GameTheme(
      id: 'ocean',
      nameTr: 'Okyanus',
      nameEn: 'Ocean',
      price: 400,
      bg: [Color(0xFF021B3A), Color(0xFF033F73), Color(0xFF0A6C9E)],
      liquids: _neonLiquids,
      accent: Color(0xFF64FFDA),
      accent2: Color(0xFFFFD740),
    ),
    GameTheme(
      id: 'sunset',
      nameTr: 'Gün Batımı',
      nameEn: 'Sunset',
      price: 700,
      bg: [Color(0xFF2B0A3D), Color(0xFF7A1F5C), Color(0xFFD84A4A)],
      liquids: _deepLiquids,
      accent: Color(0xFFFFC857),
      accent2: Color(0xFF7CF5FF),
    ),
    GameTheme(
      id: 'forest',
      nameTr: 'Orman Gecesi',
      nameEn: 'Forest Night',
      price: 1000,
      bg: [Color(0xFF04170F), Color(0xFF0B3B2A), Color(0xFF14664A)],
      liquids: _deepLiquids,
      accent: Color(0xFFB2FF59),
      accent2: Color(0xFFFF80AB),
    ),
    GameTheme(
      id: 'galaxy',
      nameTr: 'Galaksi',
      nameEn: 'Galaxy',
      price: 1500,
      bg: [Color(0xFF05000F), Color(0xFF14003D), Color(0xFF3A0CA3)],
      liquids: _neonLiquids,
      accent: Color(0xFFB388FF),
      accent2: Color(0xFF18FFFF),
    ),
  ];

  static GameTheme byId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => all.first);
}

const Color kGold = Color(0xFFFFC83D);
const Color kGoldDark = Color(0xFFFF9800);
const Color kDanger = Color(0xFFFF4D6D);
const Color kOk = Color(0xFF3DDC84);

ThemeData buildMaterialTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF7C4DFF),
      brightness: Brightness.dark,
    ),
    splashFactory: InkRipple.splashFactory,
  );
}
