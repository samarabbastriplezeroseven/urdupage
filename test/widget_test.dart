import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:urdupage/app.dart';
import 'package:urdupage/models/rich_document.dart';
import 'package:urdupage/screens/editor_screen.dart';

void main() {
  testWidgets('EditorScreen renders document text and docked Urdu keyboard', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 12, 9);
    final doc = UrduDocument(
      id: 'test-1',
      title: 'ٹیسٹ صفحہ',
      plainText: 'السلام علیکم',
      runsJson: '[]',
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: UrduPageApp(
          homeOverride: EditorScreen(initialDocument: doc),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ٹیسٹ صفحہ'), findsOneWidget);
    expect(find.text('فونیٹک اردو'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
}
