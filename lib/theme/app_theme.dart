import 'package:flutter/material.dart';

/// Metadata for a bundled open-source or system font family.
class FontOption {
  const FontOption({
    required this.family,
    required this.displayName,
    required this.urduName,
    required this.defaultLineHeight,
    required this.sampleText,
    required this.licenseNote,
  });

  final String family;
  final String displayName;
  final String urduName;
  final double defaultLineHeight;
  final String sampleText;
  final String licenseNote;
}

/// Available paper canvas backgrounds for the document editor.
enum PaperTheme {
  white('white', 'Classic White', 'سفید کاغذ', Color(0xFFFCFBF7), Color(0xFF1A1D1B)),
  cream('cream', 'Ivory Cream', 'کریم کاغذ', Color(0xFFF9F4E8), Color(0xFF201D17)),
  sepia('sepia', 'Warm Sepia', 'قدیم کاغذ', Color(0xFFF2E6CE), Color(0xFF2E2418)),
  dark('dark', 'Night Ink', 'رات کا موڈ', Color(0xFF141A18), Color(0xFFEBEFE9));

  const PaperTheme(
    this.id,
    this.label,
    this.urduLabel,
    this.background,
    this.foreground,
  );

  final String id;
  final String label;
  final String urduLabel;
  final Color background;
  final Color foreground;

  static PaperTheme fromId(String? id) {
    return PaperTheme.values.firstWhere(
      (e) => e.id == id,
      orElse: () => PaperTheme.white,
    );
  }
}

class AppFonts {
  AppFonts._();

  static const String notoNastaliq = 'NotoNastaliqUrdu';
  static const String gulzar = 'Gulzar';
  static const String amiri = 'Amiri';
  static const String scheherazade = 'ScheherazadeNew';
  static const String roboto = 'Roboto';

  static const List<FontOption> options = [
    FontOption(
      family: notoNastaliq,
      displayName: 'Noto Nastaliq Urdu',
      urduName: 'نوٹو نستعلیق اردو',
      defaultLineHeight: 2.25,
      sampleText: 'اردو پیج — خوبصورت نستعلیق تحریر',
      licenseNote: 'SIL Open Font License 1.1 (Google Noto Fonts)',
    ),
    FontOption(
      family: gulzar,
      displayName: 'Gulzar Nastaliq',
      urduName: 'گلزار نستعلیق',
      defaultLineHeight: 2.15,
      sampleText: 'گلزار نستعلیق — صاف اور دلکش خط',
      licenseNote: 'SIL Open Font License 1.1 (Google Fonts)',
    ),
    FontOption(
      family: amiri,
      displayName: 'Amiri Naskh',
      urduName: 'امیری نسخ (عربی/قرآنی)',
      defaultLineHeight: 1.75,
      sampleText: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
      licenseNote: 'SIL Open Font License 1.1 (Amiri Project)',
    ),
    FontOption(
      family: scheherazade,
      displayName: 'Scheherazade New',
      urduName: 'شہرزاد نسخ',
      defaultLineHeight: 1.7,
      sampleText: 'قرآنی و ادبی تحریروں کے لیے موزون خط',
      licenseNote: 'SIL Open Font License 1.1 (SIL International)',
    ),
    FontOption(
      family: roboto,
      displayName: 'Sans / English',
      urduName: 'سادہ انگریزی / روبوٹو',
      defaultLineHeight: 1.45,
      sampleText: 'Clean Latin & Bilingual Typography',
      licenseNote: 'Apache License 2.0 (Android System Font)',
    ),
  ];

  static FontOption byFamily(String? family) {
    return options.firstWhere(
      (f) => f.family == family,
      orElse: () => options.first,
    );
  }

  static double recommendedHeight(String? family) {
    return byFamily(family).defaultLineHeight;
  }
}

class AppPalette {
  AppPalette._();

  static const Color emerald = Color(0xFF0D5C46);
  static const Color emeraldDark = Color(0xFF083D2E);
  static const Color emeraldSoft = Color(0xFFE4F0EB);
  static const Color gold = Color(0xFFC59B27);
  static const Color goldSoft = Color(0xFFFAF3DC);
  static const Color paperWhite = Color(0xFFFCFBF7);
  static const Color inkDark = Color(0xFF1A1D1B);

  static const List<int> textColorSwatches = [
    0xFF1A1D1B, // Ink Black
    0xFF0D5C46, // Emerald
    0xFF1B3B6F, // Royal Navy
    0xFF7A1C1C, // Crimson Maroon
    0xFF5D3A1A, // Calligraphic Brown
    0xFF4A2574, // Deep Plum
    0xFF006D77, // Teal
    0xFF59626A, // Slate Grey
    0xFFC59B27, // Antique Gold
    0xFFEBEFE9, // Light Ink (for Dark Mode)
  ];

  static const List<int?> highlightSwatches = [
    null, // None
    0xFFFFF3B0, // Soft Yellow
    0xFFD8F3DC, // Mint
    0xFFDDEEF8, // Sky Blue
    0xFFFCE2DB, // Rose
    0xFFEDE0F7, // Lavender
    0xFFF5E6C4, // Sand
  ];
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppPalette.emerald,
      primary: AppPalette.emerald,
      secondary: AppPalette.gold,
      surface: AppPalette.paperWhite,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: baseScheme,
      scaffoldBackgroundColor: const Color(0xFFF4F2EC),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppPalette.emerald,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardTheme(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppPalette.emerald,
        foregroundColor: Colors.white,
      ),
      chipTheme: ChipThemeData(
        selectedColor: AppPalette.emeraldSoft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

  static ThemeData dark() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppPalette.emerald,
      primary: const Color(0xFF39A886),
      secondary: AppPalette.gold,
      surface: const Color(0xFF18201E),
      brightness: Brightness.dark,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: baseScheme,
      scaffoldBackgroundColor: const Color(0xFF101514),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF13221D),
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardTheme(
        color: const Color(0xFF192220),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Color(0xFF28876A),
        foregroundColor: Colors.white,
      ),
    );
  }
}
