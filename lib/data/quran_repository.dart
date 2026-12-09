import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AyahItem {
  const AyahItem({
    required this.number,
    required this.arabicText,
    required this.urduTranslation,
  });

  final int number;
  final String arabicText;
  final String urduTranslation;

  factory AyahItem.fromJson(Map<String, dynamic> json) {
    return AyahItem(
      number: (json['id'] as num).toInt(),
      arabicText: (json['text'] as String?) ?? '',
      urduTranslation: (json['translation'] as String?) ?? '',
    );
  }
}

class SurahInfo {
  const SurahInfo({
    required this.id,
    required this.arabicName,
    required this.transliteration,
    required this.urduTitle,
    required this.revelationType,
    required this.totalVerses,
    required this.verses,
  });

  final int id;
  final String arabicName;
  final String transliteration;
  final String urduTitle;
  final String revelationType;
  final int totalVerses;
  final List<AyahItem> verses;

  factory SurahInfo.fromJson(Map<String, dynamic> json) {
    final rawVerses = (json['verses'] as List?) ?? const [];
    return SurahInfo(
      id: (json['id'] as num).toInt(),
      arabicName: (json['name'] as String?) ?? '',
      transliteration: (json['transliteration'] as String?) ?? '',
      urduTitle: (json['translation'] as String?) ?? '',
      revelationType: (json['type'] as String?) ?? '',
      totalVerses: (json['total_verses'] as num?)?.toInt() ?? rawVerses.length,
      verses: rawVerses
          .whereType<Map>()
          .map((v) => AyahItem.fromJson(Map<String, dynamic>.from(v)))
          .toList(),
    );
  }
}

enum QuranInsertFormat {
  arabicAndUrdu('Arabic + Urdu', 'عربی مع اردو ترجمہ'),
  arabicOnly('Arabic Only', 'صرف عربی'),
  urduOnly('Urdu Translation', 'صرف اردو ترجمہ');

  const QuranInsertFormat(this.label, this.urduLabel);
  final String label;
  final String urduLabel;
}

class QuranRepository {
  List<SurahInfo>? _cache;

  Future<List<SurahInfo>> loadSurahs({AssetBundle? bundle}) async {
    if (_cache != null) return _cache!;
    final raw = await (bundle ?? rootBundle).loadString('assets/quran/quran_ur.json');
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    _cache = decoded
        .whereType<Map>()
        .map((s) => SurahInfo.fromJson(Map<String, dynamic>.from(s)))
        .toList();
    return _cache!;
  }

  List<SurahInfo> filterSurahs(List<SurahInfo> all, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all.where((s) {
      return s.id.toString() == q ||
          s.arabicName.contains(query.trim()) ||
          s.urduTitle.contains(query.trim()) ||
          s.transliteration.toLowerCase().contains(q);
    }).toList();
  }

  String formatVerseSelection({
    required SurahInfo surah,
    required int fromAyah,
    required int toAyah,
    required QuranInsertFormat format,
    bool includeCitation = true,
  }) {
    final lo = fromAyah.clamp(1, surah.verses.length);
    final hi = toAyah.clamp(lo, surah.verses.length);
    final selected = surah.verses.where((v) => v.number >= lo && v.number <= hi).toList();

    final buf = StringBuffer();
    for (final v in selected) {
      final marker = ' ﴿${_toArabicIndicDigits(v.number)}﴾';
      switch (format) {
        case QuranInsertFormat.arabicOnly:
          buf.writeln('${v.arabicText}$marker');
        case QuranInsertFormat.urduOnly:
          buf.writeln('${v.urduTranslation} (${v.number})');
        case QuranInsertFormat.arabicAndUrdu:
          buf.writeln('${v.arabicText}$marker');
          buf.writeln(v.urduTranslation);
          buf.writeln();
      }
    }

    if (includeCitation) {
      final range = lo == hi ? '$lo' : '$lo–$hi';
      buf.write('— سورة ${surah.arabicName} (${surah.id}:$range)');
    }
    return buf.toString().trimRight();
  }

  static String _toArabicIndicDigits(int value) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return value.toString().split('').map((c) {
      final idx = int.tryParse(c);
      return idx == null ? c : digits[idx];
    }).join();
  }
}

final quranRepositoryProvider = Provider<QuranRepository>((ref) {
  return QuranRepository();
});
