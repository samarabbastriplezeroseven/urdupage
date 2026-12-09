import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Represents an inline formatting span covering [start, end) in plainText.
class TextStyleRun {
  const TextStyleRun({
    required this.start,
    required this.end,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.fontFamily,
    this.fontSize,
    this.colorValue,
    this.bgColorValue,
  });

  final int start;
  final int end;
  final bool bold;
  final bool italic;
  final bool underline;
  final String? fontFamily;
  final double? fontSize;
  final int? colorValue;
  final int? bgColorValue;

  int get length => end - start;

  bool get isEmptyStyle =>
      !bold &&
      !italic &&
      !underline &&
      fontFamily == null &&
      fontSize == null &&
      colorValue == null &&
      bgColorValue == null;

  bool sameStyleAs(TextStyleRun other) {
    return bold == other.bold &&
        italic == other.italic &&
        underline == other.underline &&
        fontFamily == other.fontFamily &&
        fontSize == other.fontSize &&
        colorValue == other.colorValue &&
        bgColorValue == other.bgColorValue;
  }

  TextStyleRun copyWith({
    int? start,
    int? end,
    bool? bold,
    bool? italic,
    bool? underline,
    String? fontFamily,
    bool clearFontFamily = false,
    double? fontSize,
    bool clearFontSize = false,
    int? colorValue,
    bool clearColor = false,
    int? bgColorValue,
    bool clearBgColor = false,
  }) {
    return TextStyleRun(
      start: start ?? this.start,
      end: end ?? this.end,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      fontFamily: clearFontFamily ? null : (fontFamily ?? this.fontFamily),
      fontSize: clearFontSize ? null : (fontSize ?? this.fontSize),
      colorValue: clearColor ? null : (colorValue ?? this.colorValue),
      bgColorValue: clearBgColor ? null : (bgColorValue ?? this.bgColorValue),
    );
  }

  TextStyle toTextStyle(TextStyle base) {
    final effectiveFont = fontFamily ?? base.fontFamily;
    return base.copyWith(
      fontFamily: effectiveFont,
      fontSize: fontSize ?? base.fontSize,
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      decoration: underline ? TextDecoration.underline : TextDecoration.none,
      color: colorValue != null ? Color(colorValue!) : base.color,
      backgroundColor: bgColorValue != null ? Color(bgColorValue!) : null,
      height: effectiveFont != null ? AppFonts.recommendedHeight(effectiveFont) : base.height,
    );
  }

  Map<String, dynamic> toJson() => {
        's': start,
        'e': end,
        if (bold) 'b': true,
        if (italic) 'i': true,
        if (underline) 'u': true,
        if (fontFamily != null) 'ff': fontFamily,
        if (fontSize != null) 'fs': fontSize,
        if (colorValue != null) 'fg': colorValue,
        if (bgColorValue != null) 'bg': bgColorValue,
      };

  factory TextStyleRun.fromJson(Map<String, dynamic> json) {
    return TextStyleRun(
      start: (json['s'] as num?)?.toInt() ?? 0,
      end: (json['e'] as num?)?.toInt() ?? 0,
      bold: json['b'] == true,
      italic: json['i'] == true,
      underline: json['u'] == true,
      fontFamily: json['ff'] as String?,
      fontSize: (json['fs'] as num?)?.toDouble(),
      colorValue: (json['fg'] as num?)?.toInt(),
      bgColorValue: (json['bg'] as num?)?.toInt(),
    );
  }

  /// Normalizes, clamps to [0, textLength], drops empty styles, and merges adjacent identical runs.
  static List<TextStyleRun> normalize(List<TextStyleRun> runs, int textLength) {
    if (textLength <= 0 || runs.isEmpty) return const [];

    // Collect sorted split boundaries.
    final boundaries = <int>{0, textLength};
    final valid = <TextStyleRun>[];
    for (final r in runs) {
      final s = r.start.clamp(0, textLength);
      final e = r.end.clamp(0, textLength);
      if (e > s && !r.isEmptyStyle) {
        valid.add(r.copyWith(start: s, end: e));
        boundaries.add(s);
        boundaries.add(e);
      }
    }
    if (valid.isEmpty) return const [];

    final sortedPts = boundaries.toList()..sort();
    final merged = <TextStyleRun>[];

    for (var i = 0; i < sortedPts.length - 1; i++) {
      final segStart = sortedPts[i];
      final segEnd = sortedPts[i + 1];
      if (segEnd <= segStart) continue;

      TextStyleRun? active;
      for (final r in valid) {
        if (r.start <= segStart && r.end >= segEnd) {
          active = r.copyWith(start: segStart, end: segEnd);
        }
      }
      if (active == null || active.isEmptyStyle) continue;

      if (merged.isNotEmpty &&
          merged.last.end == active.start &&
          merged.last.sameStyleAs(active)) {
        merged[merged.length - 1] = merged.last.copyWith(end: active.end);
      } else {
        merged.add(active);
      }
    }

    return merged;
  }

  static List<TextStyleRun> decodeList(String rawJson, int textLength) {
    if (rawJson.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return const [];
      final list = decoded
          .whereType<Map>()
          .map((e) => TextStyleRun.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return normalize(list, textLength);
    } catch (_) {
      return const [];
    }
  }

  static String encodeList(List<TextStyleRun> runs) {
    return jsonEncode(runs.map((e) => e.toJson()).toList());
  }
}

enum DocumentTextAlign {
  right('right', 'Right', TextAlign.right),
  center('center', 'Center', TextAlign.center),
  left('left', 'Left', TextAlign.left),
  justify('justify', 'Justify', TextAlign.justify);

  const DocumentTextAlign(this.id, this.label, this.flutterAlign);

  final String id;
  final String label;
  final TextAlign flutterAlign;

  static DocumentTextAlign fromId(String? id) {
    return DocumentTextAlign.values.firstWhere(
      (e) => e.id == id,
      orElse: () => DocumentTextAlign.right,
    );
  }
}

class UrduDocument {
  const UrduDocument({
    required this.id,
    required this.title,
    required this.plainText,
    required this.runsJson,
    this.defaultFontFamily = AppFonts.notoNastaliq,
    this.defaultFontSize = 22.0,
    this.lineHeight = 2.25,
    this.textAlign = DocumentTextAlign.right,
    this.isRtl = true,
    this.paperTheme = PaperTheme.white,
    this.isPinned = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String plainText;
  final String runsJson;
  final String defaultFontFamily;
  final double defaultFontSize;
  final double lineHeight;
  final DocumentTextAlign textAlign;
  final bool isRtl;
  final PaperTheme paperTheme;
  final bool isPinned;
  final DateTime createdAt;
  final DateTime updatedAt;

  List<TextStyleRun> get runs => TextStyleRun.decodeList(runsJson, plainText.length);

  int get wordCount {
    final trimmed = plainText.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  }

  int get characterCount => plainText.length;

  UrduDocument copyWith({
    String? id,
    String? title,
    String? plainText,
    String? runsJson,
    String? defaultFontFamily,
    double? defaultFontSize,
    double? lineHeight,
    DocumentTextAlign? textAlign,
    bool? isRtl,
    PaperTheme? paperTheme,
    bool? isPinned,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UrduDocument(
      id: id ?? this.id,
      title: title ?? this.title,
      plainText: plainText ?? this.plainText,
      runsJson: runsJson ?? this.runsJson,
      defaultFontFamily: defaultFontFamily ?? this.defaultFontFamily,
      defaultFontSize: defaultFontSize ?? this.defaultFontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      textAlign: textAlign ?? this.textAlign,
      isRtl: isRtl ?? this.isRtl,
      paperTheme: paperTheme ?? this.paperTheme,
      isPinned: isPinned ?? this.isPinned,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'title': title,
        'plain_text': plainText,
        'runs_json': runsJson,
        'default_font_family': defaultFontFamily,
        'default_font_size': defaultFontSize,
        'line_height': lineHeight,
        'text_align': textAlign.id,
        'is_rtl': isRtl ? 1 : 0,
        'paper_theme': paperTheme.id,
        'is_pinned': isPinned ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory UrduDocument.fromDbMap(Map<String, dynamic> map) {
    return UrduDocument(
      id: map['id'] as String,
      title: (map['title'] as String?) ?? 'بلا عنوان',
      plainText: (map['plain_text'] as String?) ?? '',
      runsJson: (map['runs_json'] as String?) ?? '[]',
      defaultFontFamily: (map['default_font_family'] as String?) ?? AppFonts.notoNastaliq,
      defaultFontSize: (map['default_font_size'] as num?)?.toDouble() ?? 22.0,
      lineHeight: (map['line_height'] as num?)?.toDouble() ?? 2.25,
      textAlign: DocumentTextAlign.fromId(map['text_align'] as String?),
      isRtl: (map['is_rtl'] as num?) != 0,
      paperTheme: PaperTheme.fromId(map['paper_theme'] as String?),
      isPinned: (map['is_pinned'] as num?) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch((map['created_at'] as num?)?.toInt() ?? 0),
      updatedAt: DateTime.fromMillisecondsSinceEpoch((map['updated_at'] as num?)?.toInt() ?? 0),
    );
  }

  Map<String, dynamic> toPortableJson() => {
        'format': 'urdupage/v1',
        'title': title,
        'plainText': plainText,
        'runs': runs.map((r) => r.toJson()).toList(),
        'defaultFontFamily': defaultFontFamily,
        'defaultFontSize': defaultFontSize,
        'lineHeight': lineHeight,
        'textAlign': textAlign.id,
        'isRtl': isRtl,
        'paperTheme': paperTheme.id,
      };

  static UrduDocument fromPortableJson({
    required String id,
    required Map<String, dynamic> json,
  }) {
    final now = DateTime.now();
    final plain = (json['plainText'] as String?) ?? '';
    final rawRuns = json['runs'];
    final encodedRuns = rawRuns is List ? jsonEncode(rawRuns) : '[]';
    return UrduDocument(
      id: id,
      title: (json['title'] as String?) ?? 'Imported Document',
      plainText: plain,
      runsJson: encodedRuns,
      defaultFontFamily: (json['defaultFontFamily'] as String?) ?? AppFonts.notoNastaliq,
      defaultFontSize: (json['defaultFontSize'] as num?)?.toDouble() ?? 22.0,
      lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 2.25,
      textAlign: DocumentTextAlign.fromId(json['textAlign'] as String?),
      isRtl: json['isRtl'] != false,
      paperTheme: PaperTheme.fromId(json['paperTheme'] as String?),
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Generates clean, self-contained HTML5 reflecting inline formatting and RTL/LTR direction.
  String toHtml() {
    final buf = StringBuffer();
    final dir = isRtl ? 'rtl' : 'ltr';
    final alignCss = textAlign.id;
    final bgHex = _colorToCssHex(paperTheme.background);
    final fgHex = _colorToCssHex(paperTheme.foreground);

    buf.writeln('<!DOCTYPE html>');
    buf.writeln('<html lang="${isRtl ? 'ur' : 'en'}" dir="$dir">');
    buf.writeln('<head>');
    buf.writeln('  <meta charset="UTF-8">');
    buf.writeln('  <meta name="viewport" content="width=device-width, initial-scale=1.0">');
    buf.writeln('  <title>${_escapeHtml(title)}</title>');
    buf.writeln('  <style>');
    buf.writeln('    body { font-family: "$defaultFontFamily", "Noto Nastaliq Urdu", serif; '
        'font-size: ${defaultFontSize.toStringAsFixed(0)}px; line-height: $lineHeight; '
        'text-align: $alignCss; direction: $dir; background: $bgHex; color: $fgHex; '
        'max-width: 820px; margin: 32px auto; padding: 24px; white-space: pre-wrap; }');
    buf.writeln('    h1 { font-size: 1.4em; border-bottom: 2px solid #0D5C46; padding-bottom: 8px; }');
    buf.writeln('  </style>');
    buf.writeln('</head>');
    buf.writeln('<body>');
    buf.writeln('<h1>${_escapeHtml(title)}</h1>');
    buf.write('<div class="content">');

    final normalized = runs;
    var cursor = 0;
    for (final run in normalized) {
      if (run.start > cursor) {
        buf.write(_escapeHtml(plainText.substring(cursor, run.start)));
      }
      final chunk = _escapeHtml(plainText.substring(run.start, run.end));
      final styles = <String>[];
      if (run.bold) styles.add('font-weight:bold');
      if (run.italic) styles.add('font-style:italic');
      if (run.underline) styles.add('text-decoration:underline');
      if (run.fontFamily != null) styles.add('font-family:"${run.fontFamily}",serif');
      if (run.fontSize != null) styles.add('font-size:${run.fontSize!.toStringAsFixed(0)}px');
      if (run.colorValue != null) styles.add('color:${_argbToCssHex(run.colorValue!)}');
      if (run.bgColorValue != null) styles.add('background-color:${_argbToCssHex(run.bgColorValue!)}');
      buf.write('<span style="${styles.join(';')}">$chunk</span>');
      cursor = run.end;
    }
    if (cursor < plainText.length) {
      buf.write(_escapeHtml(plainText.substring(cursor)));
    }

    buf.writeln('</div>');
    buf.writeln('</body>');
    buf.writeln('</html>');
    return buf.toString();
  }

  /// Parses imported HTML into plain text and basic formatting spans.
  static UrduDocument fromHtml({
    required String id,
    required String title,
    required String html,
  }) {
    // Strip head/style/script tags before extracting body text.
    var cleaned = html
        .replaceAll(RegExp(r'<head[\s\S]*?</head>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|h1|h2|h3|li)>', caseSensitive: false), '\n');

    final plainBuf = StringBuffer();
    final runs = <TextStyleRun>[];
    var bold = false;
    var italic = false;
    var underline = false;

    final tagRegex = RegExp(r'<[^>]+>|[^<]+');
    for (final match in tagRegex.allMatches(cleaned)) {
      final token = match.group(0)!;
      if (token.startsWith('<')) {
        final lower = token.toLowerCase();
        if (lower.startsWith('<b') || lower.startsWith('<strong')) bold = true;
        if (lower.startsWith('</b') || lower.startsWith('</strong')) bold = false;
        if (lower.startsWith('<i') || lower.startsWith('<em')) italic = true;
        if (lower.startsWith('</i') || lower.startsWith('</em')) italic = false;
        if (lower.startsWith('<u')) underline = true;
        if (lower.startsWith('</u')) underline = false;
      } else {
        final decoded = _unescapeHtml(token);
        if (decoded.isEmpty) continue;
        final start = plainBuf.length;
        plainBuf.write(decoded);
        final end = plainBuf.length;
        if (bold || italic || underline) {
          runs.add(TextStyleRun(
            start: start,
            end: end,
            bold: bold,
            italic: italic,
            underline: underline,
          ));
        }
      }
    }

    final text = plainBuf.toString().trim();
    final now = DateTime.now();
    return UrduDocument(
      id: id,
      title: title,
      plainText: text,
      runsJson: TextStyleRun.encodeList(TextStyleRun.normalize(runs, text.length)),
      createdAt: now,
      updatedAt: now,
    );
  }

  static String _escapeHtml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  static String _unescapeHtml(String input) {
    return input
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
  }

  static String _colorToCssHex(Color color) {
    final r = (color.r * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    final g = (color.g * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    final b = (color.b * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }

  static String _argbToCssHex(int argb) {
    final rgb = (argb & 0x00FFFFFF).toRadixString(16).padLeft(6, '0');
    return '#$rgb';
  }
}

/// Built-in starter templates for creating new documents quickly.
class DocumentTemplates {
  DocumentTemplates._();

  static List<UrduDocumentTemplate> all = [
    const UrduDocumentTemplate(
      id: 'blank_urdu',
      title: 'Blank Urdu Nastaliq',
      urduTitle: 'خالی اردو صفحہ',
      subtitle: 'RTL Nastaliq canvas ready for typing',
      defaultFont: AppFonts.notoNastaliq,
      defaultFontSize: 22,
      textAlign: DocumentTextAlign.right,
      isRtl: true,
      initialText: '',
    ),
    const UrduDocumentTemplate(
      id: 'application',
      title: 'Formal Urdu Application',
      urduTitle: 'رسمی درخواست',
      subtitle: 'Structured Urdu letter/request template',
      defaultFont: AppFonts.notoNastaliq,
      defaultFontSize: 21,
      textAlign: DocumentTextAlign.right,
      isRtl: true,
      initialText:
          'بخدمت جناب پرنسپل صاحب،\n'
          'السلام علیکم!\n'
          'مؤدبانہ گزارش ہے کہ مجھے ضروری گھریلو کام کی وجہ سے دو یوم کی رخصت درکار ہے۔ براہِ کرم مورخہ ۔۔۔۔۔۔ تا ۔۔۔۔۔۔ رخصت عنایت فرمائیں۔ عین نوازش ہوگی۔\n\n'
          'العارض،\n'
          'آپ کا تابع فرمان',
    ),
    const UrduDocumentTemplate(
      id: 'poetry',
      title: 'Urdu Poetry / Ghazal',
      urduTitle: 'اردو شاعری / غزل',
      subtitle: 'Centered Gulzar Nastaliq layout for couplets',
      defaultFont: AppFonts.gulzar,
      defaultFontSize: 24,
      textAlign: DocumentTextAlign.center,
      isRtl: true,
      initialText:
          'ستاروں سے آگے جہاں اور بھی ہیں\n'
          'ابھی عشق کے امتحاں اور بھی ہیں\n\n'
          'تہی زندگی سے نہیں یہ فضائیں\n'
          'یہاں سینکڑوں کارواں اور بھی ہیں',
    ),
    const UrduDocumentTemplate(
      id: 'quran_note',
      title: 'Arabic & Quranic Study Note',
      urduTitle: 'عربی و قرآنی نوٹ',
      subtitle: 'Amiri Naskh script optimized for diacritics',
      defaultFont: AppFonts.amiri,
      defaultFontSize: 24,
      textAlign: DocumentTextAlign.right,
      isRtl: true,
      initialText:
          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ\n\n'
          'قرآنِ مجید کی منتخب آیات اور ان کا اردو ترجمہ:',
    ),
  ];
}

class UrduDocumentTemplate {
  const UrduDocumentTemplate({
    required this.id,
    required this.title,
    required this.urduTitle,
    required this.subtitle,
    required this.defaultFont,
    required this.defaultFontSize,
    required this.textAlign,
    required this.isRtl,
    required this.initialText,
  });

  final String id;
  final String title;
  final String urduTitle;
  final String subtitle;
  final String defaultFont;
  final double defaultFontSize;
  final DocumentTextAlign textAlign;
  final bool isRtl;
  final String initialText;

  UrduDocument instantiate(String id) {
    final now = DateTime.now();
    return UrduDocument(
      id: id,
      title: urduTitle,
      plainText: initialText,
      runsJson: '[]',
      defaultFontFamily: defaultFont,
      defaultFontSize: defaultFontSize,
      lineHeight: AppFonts.recommendedHeight(defaultFont),
      textAlign: textAlign,
      isRtl: isRtl,
      createdAt: now,
      updatedAt: now,
    );
  }
}
