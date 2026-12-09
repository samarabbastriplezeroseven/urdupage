import 'dart:typed_data';

/// Result of decoding an InPage paragraph byte buffer into Unicode, including
/// a byte-offset -> UTF-16 character-offset index table for aligning style spans.
class DecodedInPageParagraph {
  const DecodedInPageParagraph({
    required this.text,
    required this.byteToCharIndex,
  });

  final String text;
  final List<int> byteToCharIndex;
}

/// Result of encoding a Unicode paragraph into InPage 2.x bytes, including
/// a UTF-16 character-offset -> byte-offset index table for writing style spans.
class EncodedInPageParagraph {
  const EncodedInPageParagraph({
    required this.bytes,
    required this.charToByteIndex,
  });

  final Uint8List bytes;
  final List<int> charToByteIndex;
}

/// Bidirectional character mapping between legacy InPage (`0x04XX`) bytes and Unicode.
class InPageCharset {
  InPageCharset._();

  static const Map<int, String> codeToUnicode = {
    0x20: ' ',
    0x81: '\u0627', // ا Alef
    0x82: '\u0628', // ب Beh
    0x83: '\u067E', // پ Peh
    0x84: '\u062A', // ت Teh
    0x85: '\u0679', // ٹ Tteh
    0x86: '\u062B', // ث Theh
    0x87: '\u062C', // ج Jeem
    0x88: '\u0686', // چ Tcheh
    0x89: '\u062D', // ح Hah
    0x8A: '\u062E', // خ Khah
    0x8B: '\u062F', // د Dal
    0x8C: '\u0688', // ڈ Ddal
    0x8D: '\u0630', // ذ Thal
    0x8E: '\u0631', // ر Reh
    0x8F: '\u0691', // ڑ Rreh
    0x90: '\u0632', // ز Zain
    0x91: '\u0698', // ژ Jeh
    0x92: '\u0633', // س Seen
    0x93: '\u0634', // ش Sheen
    0x94: '\u0635', // ص Sad
    0x95: '\u0636', // ض Dad
    0x96: '\u0637', // ط Tah
    0x97: '\u0638', // ظ Zah
    0x98: '\u0639', // ع Ain
    0x99: '\u063A', // غ Ghain
    0x9A: '\u0641', // ف Feh
    0x9B: '\u0642', // ق Qaf
    0x9C: '\u06A9', // ک Keheh
    0x9D: '\u06AF', // گ Gaf
    0x9E: '\u0644', // ل Lam
    0x9F: '\u0645', // م Meem
    0xA0: '\u0646', // ن Noon
    0xA1: '\u06BA', // ں Noon Ghunna
    0xA2: '\u0648', // و Waw
    0xA3: '\u0626', // ئ Yeh with Hamza above
    0xA4: '\u06CC', // ی Farsi Yeh
    0xA5: '\u06D2', // ے Yeh Barree
    0xA6: '\u06C1', // ہ Heh Goal
    0xA7: '\u06BE', // ھ Heh Doachashmee
    0xA8: '\u0629', // ة Teh Marbuta
    0xA9: '\u064E', // َ Zabar / Fatha
    0xAA: '\u0650', // ِ Zer / Kasra
    0xAB: '\u064F', // ُ Pesh / Damma
    0xAC: '\u0651', // ّ Shadda / Tashdeed
    0xAD: '\u0652', // ْ Sukun / Jazm
    0xAE: '\u06C3', // ۃ Teh Marbuta Goal
    0xAF: '\u06C2', // ۂ Heh Goal with Hamza
    0xB0: '\u064C', // ٌ Dammatan
    0xB1: '\u064D', // ٍ Kasratan
    0xB2: '\u0674', // ٴ High Hamza
    0xB3: '\u0653', // ٓ Maddah above
    0xB4: '\u0622', // آ Alef Maddah (direct)
    0xB5: '\u0623', // أ Alef with Hamza above
    0xB6: '\u0624', // ؤ Waw with Hamza above
    0xB7: '\u0625', // إ Alef with Hamza below
    0xB8: '\u0621', // ء Hamza
    0xB9: '\u0640', // ـ Tatweel
    0xBC: '\u06D3', // ۓ Yeh Barree with Hamza
    0xBD: '\u0670', // ٰ Khari Zabar
    0xBE: '\u0656', // ٖ Subscript Alef (Khari Zer)
    0xBF: '\u0654', // ٔ Hamza above
    0xC0: '\u0655', // ٕ Hamza below
    0xC7: '\u064B', // ً Fathatan (Do Zabar)
    // Pashto & Sindhi extensions
    0xC8: '\u067C', // ټ Pashto Teh with ring
    0xC9: '\u0681', // ځ Pashto Hah with hamza
    0xCA: '\u0685', // څ Pashto Hah with 3 dots
    0xCB: '\u0689', // ډ Pashto Dal with ring
    0xCC: '\u0693', // ړ Pashto Reh with ring
    0xCD: '\u0696', // ږ Pashto Reh with dot below and above
    0xCE: '\u069A', // ښ Pashto Seen with dot below and above
    0xCF: '\u06AB', // ګ Pashto Kaf with ring
    0xD0: '\u06F0', // ۰
    0xD1: '\u06F1', // ۱
    0xD2: '\u06F2', // ۲
    0xD3: '\u06F3', // ۳
    0xD4: '\u06F4', // ۴
    0xD5: '\u06F5', // ۵
    0xD6: '\u06F6', // ۶
    0xD7: '\u06F7', // ۷
    0xD8: '\u06F8', // ۸
    0xD9: '\u06F9', // ۹
    0xDA: '!',
    0xDB: ')',
    0xDC: '(',
    0xDD: '\u061F', // ؟
    0xDE: '\u06BC', // ڼ Pashto Noon with ring
    0xDF: '/',
    0xE0: '\u061F', // ؟
    0xE1: ')',
    0xE2: '(',
    0xE3: '\u06CD', // ۍ Pashto Yeh with tail
    0xE4: '\u06D0', // ې Pashto E
    0xE5: '\u2018', // ‘
    0xE6: '\u2019', // ’
    0xE7: '\u201C', // “
    0xE8: '\u201D', // ”
    0xE9: ':',
    0xEA: '\u061B', // ؛
    0xEB: '\u067B', // ٻ Sindhi Beeh
    0xEC: '\u0680', // ڀ Sindhi Beheh
    0xED: '\u060C', // ،
    0xEE: '\u0684', // ڄ Sindhi Dyeh
    0xEF: '\uFDFA', // ﷺ
    0xF0: '\u0613', // ؓ
    0xF1: '\u0612', // ؒ
    0xF2: '\u0611', // ؑ
    0xF3: '\u06D4', // ۔
    0xF4: '\u06B3', // ڳ Sindhi Gueh
    0xF5: '\u06BB', // ڻ Sindhi Rnoon
    0xF6: '\u06A6', // ڦ Sindhi Peheh
    0xF7: '\u068A', // ڊ Sindhi Dal with dot
    0xF8: '\u068F', // ڏ Sindhi Ddal
    0xF9: '\u0683', // ڃ Sindhi Nyeh
  };

  static final Map<String, int> unicodeToCode = _buildReverseMap();

  static Map<String, int> _buildReverseMap() {
    final map = <String, int>{};
    // Prefer canonical primary mappings first.
    codeToUnicode.forEach((code, ch) {
      map.putIfAbsent(ch, () => code);
    });
    // Canonical Urdu overrides for duplicate punctuation slots.
    map['('] = 0xDC;
    map[')'] = 0xDB;
    map['\u061F'] = 0xDD;
    map['\u060C'] = 0xED;
    map['\u06D4'] = 0xF3;
    // Arabic Kaf & Yeh fallbacks so Arabic text encodes cleanly for InPage 2.x.
    map['\u0643'] = 0x9C; // ك -> ک
    map['\u064A'] = 0xA4; // ي -> ی
    map['\u0649'] = 0xA4; // ى -> ی
    map['\u0647'] = 0xA6; // ه -> ہ
    // Arabic-Indic digits ٠..٩
    const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      map[arabicIndic[i]] = 0xD0 + i;
    }
    return map;
  }

  /// Decodes a single raw paragraph (excluding trailing 0x0D) into Unicode text
  /// while tracking byte-offset -> char-offset mapping.
  static DecodedInPageParagraph decodeParagraph(Uint8List raw) {
    final buf = StringBuffer();
    final byteToChar = List<int>.filled(raw.length + 1, 0);
    var i = 0;
    var charPos = 0;

    while (i < raw.length) {
      byteToChar[i] = charPos;
      final b = raw[i];
      if (b == 0x0D) {
        i++;
        continue;
      }
      if (b == 0x04 && i + 1 < raw.length) {
        final c = raw[i + 1];
        byteToChar[i + 1] = charPos;
        // Combine Alef + Maddah (0x04 0x81 0x04 0xB3) into canonical U+0622 آ.
        if (c == 0x81 &&
            i + 3 < raw.length &&
            raw[i + 2] == 0x04 &&
            raw[i + 3] == 0xB3) {
          byteToChar[i + 2] = charPos;
          byteToChar[i + 3] = charPos;
          buf.write('\u0622');
          charPos += 1;
          i += 4;
          continue;
        }
        final mapped = codeToUnicode[c];
        if (mapped != null) {
          buf.write(mapped);
          charPos += mapped.length;
        }
        i += 2;
      } else if (b == 0x09) {
        buf.write('\t');
        charPos += 1;
        i += 1;
      } else if (b >= 0x20 && b <= 0x7E) {
        buf.writeCharCode(b);
        charPos += 1;
        i += 1;
      } else {
        i += 1;
      }
    }
    byteToChar[raw.length] = charPos;
    return DecodedInPageParagraph(text: buf.toString(), byteToCharIndex: byteToChar);
  }

  /// Encodes a single Unicode paragraph (without newline) into InPage 2.x bytes
  /// terminated with `0x0D`.
  static EncodedInPageParagraph encodeParagraph(String paragraph) {
    final out = BytesBuilder(copy: false);
    final charToByte = List<int>.filled(paragraph.length + 1, 0);

    for (var i = 0; i < paragraph.length; i++) {
      charToByte[i] = out.length;
      final ch = paragraph[i];
      final unit = ch.codeUnitAt(0);

      if (ch == '\u0622') {
        // Canonical InPage encoding for آ is Alef + Maddah.
        out.add(const [0x04, 0x81, 0x04, 0xB3]);
      } else if (ch == ' ') {
        out.add(const [0x04, 0x20]);
      } else if (ch == '\t') {
        out.addByte(0x09);
      } else if (unicodeToCode.containsKey(ch)) {
        out.add([0x04, unicodeToCode[ch]!]);
      } else if (unit >= 0x20 && unit <= 0x7E) {
        out.addByte(unit);
      } else {
        // Unsupported non-ASCII fallback to space so byte offsets stay consistent.
        out.add(const [0x04, 0x20]);
      }
    }
    charToByte[paragraph.length] = out.length;
    out.addByte(0x0D);
    return EncodedInPageParagraph(
      bytes: out.toBytes(),
      charToByteIndex: charToByte,
    );
  }
}
