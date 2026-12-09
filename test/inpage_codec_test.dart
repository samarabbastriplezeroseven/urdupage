import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:urdupage/inpage/inpage_charset.dart';
import 'package:urdupage/inpage/inpage_codec.dart';
import 'package:urdupage/inpage/ole2_codec.dart';
import 'package:urdupage/models/rich_document.dart';

void main() {
  group('Ole2Codec', () {
    test('writes and reads regular + mini streams cleanly', () {
      final big = Uint8List.fromList(List.generate(6000, (i) => (i * 7) & 0xFF));
      final small = Uint8List.fromList(List.generate(1316, (i) => (i + 3) & 0xFF));

      final cfbf = Ole2Codec.writeStreams({
        'InPage100': big,
        'DocumentInfo': small,
      });

      expect(Ole2Codec.isOle2(cfbf), isTrue);
      final readBack = Ole2Codec.readStreams(cfbf);
      expect(readBack['InPage100'], equals(big));
      expect(readBack['DocumentInfo'], equals(small));
    });
  });

  group('InPageCharset', () {
    test('encodes and decodes Urdu, CNIC/English, diacritics, and punctuation', () {
      const sample = 'اقرار نامہ بیع: شناختی کارڈ نمبر 38401-9764102-1، آمدنی (۲۰۲۶)۔';
      final enc = InPageCharset.encodeParagraph(sample);
      expect(enc.bytes.last, 0x0D);
      final dec = InPageCharset.decodeParagraph(
        Uint8List.sublistView(enc.bytes, 0, enc.bytes.length - 1),
      );
      expect(dec.text, sample);
    });
  });

  group('InPageCodec round-trip', () {
    test('encodes and decodes UrduDocument with formatting runs', () {
      final now = DateTime(2026, 12, 9);
      const text = '(اقرار نامہ بیع)\nفریق اول: محمد طاہر 38401-9764102-1۔\nگواہان موجود ہیں۔';
      final runs = TextStyleRun.normalize([
        const TextStyleRun(start: 0, end: 16, bold: true, fontSize: 24),
        const TextStyleRun(start: 17, end: 26, italic: true, underline: true),
      ], text.length);

      final doc = UrduDocument(
        id: 'inp-test-1',
        title: 'Plot Sale',
        plainText: text,
        runsJson: TextStyleRun.encodeList(runs),
        defaultFontSize: 18,
        pageSize: PageSizePreset.legal,
        marginTopMm: 102,
        createdAt: now,
        updatedAt: now,
      );

      final bytes = InPageCodec.encode(doc);
      expect(InPageCodec.canDecode(bytes), isTrue);

      final decoded = InPageCodec.decode(bytes, id: 'decoded-1', title: 'Plot Sale');
      expect(decoded.plainText, text);
      expect(decoded.runs.any((r) => r.bold && r.fontSize == 24), isTrue);
      expect(decoded.runs.any((r) => r.italic && r.underline), isTrue);
    });
  });
}
