import 'package:flutter_test/flutter_test.dart';
import 'package:urdupage/keyboards/keyboard_layouts.dart';

void main() {
  group('KeyboardLayouts', () {
    test('provides normal, shift, and symbols layers for all 4 layouts', () {
      for (final kind in KeyboardLayoutKind.values) {
        for (final layer in KeyboardLayer.values) {
          final rows = KeyboardLayouts.rowsFor(kind, layer);
          expect(rows.length, 4, reason: '$kind $layer should have 4 rows');
          for (final row in rows) {
            expect(row, isNotEmpty);
          }
        }
      }
    });

    test('Urdu Phonetic normal and shift include core Urdu glyphs', () {
      final normalChars = KeyboardLayouts.rowsFor(
        KeyboardLayoutKind.phonetic,
        KeyboardLayer.normal,
      ).expand((r) => r).map((k) => k.output).toSet();

      expect(normalChars, containsAll(['ا', 'ب', 'پ', 'ت', 'س', 'ق', 'ل', 'م', 'ن', 'و', 'ی', 'ے']));

      final shiftChars = KeyboardLayouts.rowsFor(
        KeyboardLayoutKind.phonetic,
        KeyboardLayer.shift,
      ).expand((r) => r).map((k) => k.output).toSet();

      expect(shiftChars, containsAll(['ٹ', 'ڈ', 'ڑ', 'ں', 'آ', 'غ', 'خ', 'ﷺ']));
    });
  });
}
