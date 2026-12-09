import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urdupage/editor/rich_urdu_controller.dart';
import 'package:urdupage/models/rich_document.dart';
import 'package:urdupage/theme/app_theme.dart';

void main() {
  group('RichUrduTextController & RichDocument', () {
    test('inserts text at cursor, backspaces, and maintains Undo/Redo', () {
      final ctrl = RichUrduTextController(text: 'اردو');
      ctrl.selection = const TextSelection.collapsed(offset: 4);

      ctrl.insertTextAtCursor(' پیج');
      expect(ctrl.text, 'اردو پیج');
      expect(ctrl.selection.baseOffset, 8);

      ctrl.backspaceAtCursor();
      expect(ctrl.text, 'اردو پی');

      expect(ctrl.canUndo, isTrue);
      ctrl.undo();
      expect(ctrl.text, 'اردو پیج');

      ctrl.undo();
      expect(ctrl.text, 'اردو');

      expect(ctrl.canRedo, isTrue);
      ctrl.redo();
      expect(ctrl.text, 'اردو پیج');
    });

    test('applies bold, color, and font family to selected range and merges runs', () {
      final ctrl = RichUrduTextController(text: 'السلام علیکم دوستو');
      ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 6);
      ctrl.toggleBold();
      ctrl.applyTextColor(0xFF0D5C46);
      ctrl.applyFontFamily(AppFonts.amiri);

      expect(ctrl.runs.length, 1);
      expect(ctrl.runs.first.start, 0);
      expect(ctrl.runs.first.end, 6);
      expect(ctrl.runs.first.bold, isTrue);
      expect(ctrl.runs.first.colorValue, 0xFF0D5C46);
      expect(ctrl.runs.first.fontFamily, AppFonts.amiri);

      // Toggling bold again turns it off across the range
      ctrl.toggleBold();
      expect(ctrl.runs.first.bold, isFalse);
    });

    test('serializes runs JSON, exports HTML, and imports HTML round-trip', () {
      final now = DateTime(2026, 12, 9);
      const text = 'خوش آمدید';
      final runs = [
        const TextStyleRun(start: 0, end: 3, bold: true, colorValue: 0xFF0D5C46),
      ];
      final doc = UrduDocument(
        id: 'doc-1',
        title: 'Test Title',
        plainText: text,
        runsJson: TextStyleRun.encodeList(runs),
        createdAt: now,
        updatedAt: now,
      );

      final html = doc.toHtml();
      expect(html, contains('dir="rtl"'));
      expect(html, contains('font-weight:bold'));
      expect(html, contains('خوش'));

      final imported = UrduDocument.fromHtml(
        id: 'doc-2',
        title: 'Imported',
        html: '<p><b>سلام</b> دنیا</p>',
      );
      expect(imported.plainText, 'سلام دنیا');
      expect(imported.runs.length, 1);
      expect(imported.runs.first.bold, isTrue);
      expect(imported.runs.first.start, 0);
      expect(imported.runs.first.end, 4);
    });
  });
}
