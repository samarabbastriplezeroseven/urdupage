/// Supported built-in keyboard layouts.
enum KeyboardLayoutKind {
  phonetic('phonetic', 'Phonetic', 'فونیٹک'),
  aftab('aftab', 'Aftab', 'آفتاب'),
  arabic('arabic', 'Arabic', 'عربی'),
  english('english', 'English', 'ENG');

  const KeyboardLayoutKind(this.id, this.englishLabel, this.nativeLabel);
  final String id;
  final String englishLabel;
  final String nativeLabel;

  static KeyboardLayoutKind fromId(String? id) {
    return KeyboardLayoutKind.values.firstWhere(
      (e) => e.id == id,
      orElse: () => KeyboardLayoutKind.phonetic,
    );
  }
}

enum KeyboardLayer { normal, shift, symbols }

class KeySpec {
  const KeySpec.char(this.label, {String? output, this.flex = 1.0})
      : output = output ?? label,
        action = KeyAction.insert;

  const KeySpec.action(this.action, this.label, {this.flex = 1.4}) : output = '';

  final String label;
  final String output;
  final KeyAction action;
  final double flex;
}

enum KeyAction { insert, shift, backspace, symbols, space, enter }

class KeyboardLayouts {
  KeyboardLayouts._();

  /// Quick diacritics / Urdu punctuation strip shown above the keyboard rows.
  static const List<KeySpec> quickDiacritics = [
    KeySpec.char('َ', output: '\u064E'), // Zabar / Fatha
    KeySpec.char('ِ', output: '\u0650'), // Zer / Kasra
    KeySpec.char('ُ', output: '\u064F'), // Pesh / Damma
    KeySpec.char('ّ', output: '\u0651'), // Tashdeed / Shadda
    KeySpec.char('ْ', output: '\u0652'), // Jazm / Sukun
    KeySpec.char('ٰ', output: '\u0670'), // Khari Zabar
    KeySpec.char('ً', output: '\u064B'), // Do Zabar
    KeySpec.char('۔'), // Urdu Full Stop
    KeySpec.char('،'), // Urdu Comma
    KeySpec.char('؟'), // Urdu Question Mark
    KeySpec.char('ﷺ'), // Sallallahu Alayhi Wasallam
    KeySpec.char('؏'), // Misra / Sher mark
  ];

  static List<List<KeySpec>> rowsFor(KeyboardLayoutKind kind, KeyboardLayer layer) {
    if (layer == KeyboardLayer.symbols) {
      return kind == KeyboardLayoutKind.english ? _englishSymbols : _rtlSymbols;
    }
    switch (kind) {
      case KeyboardLayoutKind.phonetic:
        return layer == KeyboardLayer.shift ? _phoneticShift : _phoneticNormal;
      case KeyboardLayoutKind.aftab:
        return layer == KeyboardLayer.shift ? _aftabShift : _aftabNormal;
      case KeyboardLayoutKind.arabic:
        return layer == KeyboardLayer.shift ? _arabicShift : _arabicNormal;
      case KeyboardLayoutKind.english:
        return layer == KeyboardLayer.shift ? _englishShift : _englishNormal;
    }
  }

  static String spaceBarLabel(KeyboardLayoutKind kind) {
    switch (kind) {
      case KeyboardLayoutKind.phonetic:
        return 'فونیٹک اردو';
      case KeyboardLayoutKind.aftab:
        return 'آفتاب اردو';
      case KeyboardLayoutKind.arabic:
        return 'العربية';
      case KeyboardLayoutKind.english:
        return 'English';
    }
  }

  static List<KeySpec> _chars(List<String> items) =>
      items.map((c) => KeySpec.char(c)).toList(growable: false);

  static List<KeySpec> _bottomRow(KeyboardLayoutKind kind) => [
        const KeySpec.action(KeyAction.symbols, '۱۲۳', flex: 1.4),
        const KeySpec.char('،', flex: 0.9),
        KeySpec.action(KeyAction.space, spaceBarLabel(kind), flex: 4.4),
        const KeySpec.char('۔', flex: 0.9),
        const KeySpec.action(KeyAction.enter, '↵', flex: 1.5),
      ];

  static List<KeySpec> _englishBottomRow() => const [
        KeySpec.action(KeyAction.symbols, '?123', flex: 1.4),
        KeySpec.char(',', flex: 0.9),
        KeySpec.action(KeyAction.space, 'English', flex: 4.4),
        KeySpec.char('.', flex: 0.9),
        KeySpec.action(KeyAction.enter, '↵', flex: 1.5),
      ];

  // 1. URDU PHONETIC (Traditional InPage Phonetic alignment)
  static final List<List<KeySpec>> _phoneticNormal = [
    _chars(['ق', 'و', 'ع', 'ر', 'ت', 'ے', 'ء', 'ی', 'ہ', 'پ']),
    _chars(['ا', 'س', 'د', 'ف', 'گ', 'ح', 'ج', 'ک', 'ل']),
    [
      const KeySpec.action(KeyAction.shift, '⇧', flex: 1.35),
      ..._chars(['ز', 'ش', 'چ', 'ط', 'ب', 'ن', 'م']),
      const KeySpec.action(KeyAction.backspace, '⌫', flex: 1.35),
    ],
    _bottomRow(KeyboardLayoutKind.phonetic),
  ];

  static final List<List<KeySpec>> _phoneticShift = [
    _chars(['ْ', 'ﷺ', 'ؑ', 'ڑ', 'ٹ', 'ّ', 'ھ', 'ٰ', 'ۃ', 'ُ']),
    _chars(['آ', 'ص', 'ڈ', 'َ', 'غ', 'ھ', 'ض', 'خ', 'ِ']),
    [
      const KeySpec.action(KeyAction.shift, '⇩', flex: 1.35),
      ..._chars(['ذ', 'ژ', 'ث', 'ظ', 'ؒ', 'ں', 'ؤ']),
      const KeySpec.action(KeyAction.backspace, '⌫', flex: 1.35),
    ],
    _bottomRow(KeyboardLayoutKind.phonetic),
  ];

  // 2. URDU AFTAB (Classic Aftab layout)
  static final List<List<KeySpec>> _aftabNormal = [
    _chars(['ج', 'و', 'چ', 'ق', 'ط', 'پ', 'ف', 'ش', 'ث', 'ظ']),
    _chars(['ن', 'ا', 'ی', 'ر', 'ت', 'ک', 'م', 'س', 'د']),
    [
      const KeySpec.action(KeyAction.shift, '⇧', flex: 1.35),
      ..._chars(['ے', 'ہ', 'ل', 'ب', 'ع', 'گ', 'پ']),
      const KeySpec.action(KeyAction.backspace, '⌫', flex: 1.35),
    ],
    _bottomRow(KeyboardLayoutKind.aftab),
  ];

  static final List<List<KeySpec>> _aftabShift = [
    _chars(['ض', 'ؤ', 'ح', 'خ', 'ص', 'ٹ', 'ڑ', 'ڈ', 'ذ', 'ژ']),
    _chars(['ں', 'آ', 'ئ', 'غ', 'ھ', 'ۃ', 'ء', 'ع', 'ز']),
    [
      const KeySpec.action(KeyAction.shift, '⇩', flex: 1.35),
      ..._chars(['ؤ', 'ۂ', '۔', '،', '؟', 'ٔ', 'ؒ']),
      const KeySpec.action(KeyAction.backspace, '⌫', flex: 1.35),
    ],
    _bottomRow(KeyboardLayoutKind.aftab),
  ];

  // 3. ARABIC (Standard 101/Arabic keyboard)
  static final List<List<KeySpec>> _arabicNormal = [
    _chars(['ض', 'ص', 'ث', 'ق', 'ف', 'غ', 'ع', 'ه', 'خ', 'ح', 'ج']),
    _chars(['ش', 'س', 'ي', 'ب', 'ل', 'ا', 'ت', 'ن', 'م', 'ك', 'ط']),
    [
      const KeySpec.action(KeyAction.shift, '⇧', flex: 1.3),
      ..._chars(['ئ', 'ء', 'ؤ', 'ر', 'لا', 'ى', 'ة', 'و', 'ز', 'ظ']),
      const KeySpec.action(KeyAction.backspace, '⌫', flex: 1.3),
    ],
    _bottomRow(KeyboardLayoutKind.arabic),
  ];

  static final List<List<KeySpec>> _arabicShift = [
    _chars(['َ', 'ً', 'ُ', 'ٌ', 'لإ', 'إ', '‘', '÷', '×', '؛', '<']),
    _chars(['ِ', 'ٍ', ']', '[', 'لأ', 'أ', 'ـ', '،', '/', ':', '"']),
    [
      const KeySpec.action(KeyAction.shift, '⇩', flex: 1.3),
      ..._chars(['~', 'ْ', '}', '{', 'لآ', 'آ', '’', ',', '.', '؟']),
      const KeySpec.action(KeyAction.backspace, '⌫', flex: 1.3),
    ],
    _bottomRow(KeyboardLayoutKind.arabic),
  ];

  // 4. ENGLISH QWERTY
  static final List<List<KeySpec>> _englishNormal = [
    _chars(['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p']),
    _chars(['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l']),
    [
      const KeySpec.action(KeyAction.shift, '⇧', flex: 1.35),
      ..._chars(['z', 'x', 'c', 'v', 'b', 'n', 'm']),
      const KeySpec.action(KeyAction.backspace, '⌫', flex: 1.35),
    ],
    _englishBottomRow(),
  ];

  static final List<List<KeySpec>> _englishShift = [
    _chars(['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P']),
    _chars(['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L']),
    [
      const KeySpec.action(KeyAction.shift, '⇩', flex: 1.35),
      ..._chars(['Z', 'X', 'C', 'V', 'B', 'N', 'M']),
      const KeySpec.action(KeyAction.backspace, '⌫', flex: 1.35),
    ],
    _englishBottomRow(),
  ];

  // SYMBOLS & NUMBERS
  static final List<List<KeySpec>> _rtlSymbols = [
    _chars(['۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹', '۰']),
    _chars(['1', '2', '3', '4', '5', '6', '7', '8', '9', '0']),
    [
      ..._chars(['(', ')', '﴿', '﴾', '«', '»', '!', '؟', '؛', '…']),
      const KeySpec.action(KeyAction.backspace, '⌫', flex: 1.3),
    ],
    [
      const KeySpec.action(KeyAction.symbols, 'ابج', flex: 1.4),
      const KeySpec.char('-', flex: 0.9),
      const KeySpec.action(KeyAction.space, 'Space', flex: 4.4),
      const KeySpec.char(':', flex: 0.9),
      const KeySpec.action(KeyAction.enter, '↵', flex: 1.5),
    ],
  ];

  static final List<List<KeySpec>> _englishSymbols = [
    _chars(['1', '2', '3', '4', '5', '6', '7', '8', '9', '0']),
    _chars(['@', '#', r'$', '_', '&', '-', '+', '(', ')', '/']),
    [
      ..._chars(['*', '"', "'", ':', ';', '!', '?']),
      const KeySpec.action(KeyAction.backspace, '⌫', flex: 1.4),
    ],
    [
      const KeySpec.action(KeyAction.symbols, 'ABC', flex: 1.4),
      const KeySpec.char(',', flex: 0.9),
      const KeySpec.action(KeyAction.space, 'Space', flex: 4.4),
      const KeySpec.char('.', flex: 0.9),
      const KeySpec.action(KeyAction.enter, '↵', flex: 1.5),
    ],
  ];
}
