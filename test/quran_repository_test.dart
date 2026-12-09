import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urdupage/data/quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads all 114 surahs from quran_ur.json and formats Ayah range', () async {
    final repo = QuranRepository();
    final surahs = await repo.loadSurahs(bundle: rootBundle);

    expect(surahs.length, 114);
    expect(surahs.first.id, 1);
    expect(surahs.first.verses.length, 7);

    final formatted = repo.formatVerseSelection(
      surah: surahs.first,
      fromAyah: 1,
      toAyah: 2,
      format: QuranInsertFormat.arabicAndUrdu,
    );
    expect(formatted, contains('﴿١﴾'));
    expect(formatted, contains('﴿٢﴾'));
    expect(formatted, contains('(1:1–2)'));
  });
}
