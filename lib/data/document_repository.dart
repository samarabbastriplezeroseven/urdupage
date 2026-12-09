import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../models/rich_document.dart';
import '../theme/app_theme.dart';

final documentRepositoryProvider = Provider<DocumentRepository>((ref) {
  return DocumentRepository();
});

enum DocumentSortBy {
  updatedDesc('updated', 'Recently Modified'),
  titleAsc('title', 'Title A–Z');

  const DocumentSortBy(this.id, this.label);
  final String id;
  final String label;
}

class DocumentRepository {
  Database? _db;
  static const _table = 'documents';
  static const _uuid = Uuid();

  Future<Database> _database() async {
    if (_db != null) return _db!;
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, 'urdupage.db');
    _db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_table (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            plain_text TEXT NOT NULL,
            runs_json TEXT NOT NULL,
            default_font_family TEXT NOT NULL,
            default_font_size REAL NOT NULL,
            line_height REAL NOT NULL,
            text_align TEXT NOT NULL,
            is_rtl INTEGER NOT NULL,
            paper_theme TEXT NOT NULL,
            is_pinned INTEGER NOT NULL,
            page_size TEXT NOT NULL DEFAULT 'a4',
            is_landscape INTEGER NOT NULL DEFAULT 0,
            margin_top_mm REAL NOT NULL DEFAULT 18.0,
            margin_bottom_mm REAL NOT NULL DEFAULT 16.0,
            margin_horizontal_mm REAL NOT NULL DEFAULT 15.0,
            column_count INTEGER NOT NULL DEFAULT 1,
            border_style TEXT NOT NULL DEFAULT 'none',
            letter_spacing REAL NOT NULL DEFAULT 0.0,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_docs_updated ON $_table (updated_at DESC)');
        await db.execute('CREATE INDEX idx_docs_pinned ON $_table (is_pinned, updated_at DESC)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          const cols = [
            "ALTER TABLE $_table ADD COLUMN page_size TEXT NOT NULL DEFAULT 'a4'",
            'ALTER TABLE $_table ADD COLUMN is_landscape INTEGER NOT NULL DEFAULT 0',
            'ALTER TABLE $_table ADD COLUMN margin_top_mm REAL NOT NULL DEFAULT 18.0',
            'ALTER TABLE $_table ADD COLUMN margin_bottom_mm REAL NOT NULL DEFAULT 16.0',
            'ALTER TABLE $_table ADD COLUMN margin_horizontal_mm REAL NOT NULL DEFAULT 15.0',
            'ALTER TABLE $_table ADD COLUMN column_count INTEGER NOT NULL DEFAULT 1',
            "ALTER TABLE $_table ADD COLUMN border_style TEXT NOT NULL DEFAULT 'none'",
            'ALTER TABLE $_table ADD COLUMN letter_spacing REAL NOT NULL DEFAULT 0.0',
          ];
          for (final sql in cols) {
            try {
              await db.execute(sql);
            } catch (_) {}
          }
        }
      },
    );
    await _seedIfEmpty(_db!);
    return _db!;
  }

  Future<void> _seedIfEmpty(Database db) async {
    final count = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM $_table'),
        ) ??
        0;
    if (count > 0) return;

    final now = DateTime.now();
    const welcomeText =
        'اردو پیج (UrduPage) میں خوش آمدید!\n'
        'یہ ایک مکمل آف لائن اردو اور عربی نستعلیق ایڈیٹر ہے۔\n\n'
        'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ\n\n'
        'اہم خصوصیات:\n'
        '• فونیٹک، آفتاب، عربی اور انگریزی بلٹ ان کی بورڈز\n'
        '• نوٹو نستعلیق، گلزار، امیری اور شہرزاد اوپن سورس فونٹس\n'
        '• بول کر لکھیں (Voice Typing) اور سنیں (Read Aloud)\n'
        '• مکمل قرآنِ مجید سے آیات و ترجمہ شامل کریں\n'
        '• پی ڈی ایف (PDF)، ایچ ٹی ایم ایل اور ٹیکسٹ میں ایکسپورٹ کریں';

    const ayahLine = 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ';
    final ayahStart = welcomeText.indexOf(ayahLine);
    final headerEnd = welcomeText.indexOf('\n');

    final seedRuns = TextStyleRun.normalize([
      TextStyleRun(
        start: 0,
        end: headerEnd,
        bold: true,
        fontSize: 25,
        colorValue: 0xFF0D5C46,
      ),
      if (ayahStart >= 0)
        TextStyleRun(
          start: ayahStart,
          end: ayahStart + ayahLine.length,
          bold: true,
          fontFamily: AppFonts.amiri,
          fontSize: 26,
          colorValue: 0xFF0D5C46,
        ),
    ], welcomeText.length);

    final seed = UrduDocument(
      id: _uuid.v4(),
      title: 'خوش آمدید — اردو پیج رہنما',
      plainText: welcomeText,
      runsJson: TextStyleRun.encodeList(seedRuns),
      defaultFontFamily: AppFonts.notoNastaliq,
      defaultFontSize: 21,
      lineHeight: 2.25,
      textAlign: DocumentTextAlign.right,
      isRtl: true,
      paperTheme: PaperTheme.white,
      isPinned: true,
      createdAt: now,
      updatedAt: now,
    );
    await db.insert(_table, seed.toDbMap());
  }

  Future<List<UrduDocument>> listDocuments({
    String query = '',
    bool pinnedOnly = false,
    DocumentSortBy sortBy = DocumentSortBy.updatedDesc,
  }) async {
    final db = await _database();
    final whereParts = <String>[];
    final args = <Object?>[];

    if (pinnedOnly) {
      whereParts.add('is_pinned = 1');
    }
    final q = query.trim();
    if (q.isNotEmpty) {
      whereParts.add('(title LIKE ? OR plain_text LIKE ?)');
      args.add('%$q%');
      args.add('%$q%');
    }

    final orderBy = sortBy == DocumentSortBy.titleAsc
        ? 'is_pinned DESC, title COLLATE NOCASE ASC'
        : 'is_pinned DESC, updated_at DESC';

    final rows = await db.query(
      _table,
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: orderBy,
    );
    return rows.map(UrduDocument.fromDbMap).toList();
  }

  Future<UrduDocument?> getDocument(String id) async {
    final db = await _database();
    final rows = await db.query(_table, where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return UrduDocument.fromDbMap(rows.first);
  }

  Future<void> saveDocument(UrduDocument doc) async {
    final db = await _database();
    await db.insert(
      _table,
      doc.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteDocument(String id) async {
    final db = await _database();
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  Future<UrduDocument?> duplicateDocument(String id) async {
    final original = await getDocument(id);
    if (original == null) return null;
    final now = DateTime.now();
    final copy = original.copyWith(
      id: _uuid.v4(),
      title: '${original.title} (کاپی)',
      isPinned: false,
      createdAt: now,
      updatedAt: now,
    );
    await saveDocument(copy);
    return copy;
  }

  Future<void> togglePin(String id) async {
    final doc = await getDocument(id);
    if (doc == null) return;
    await saveDocument(doc.copyWith(
      isPinned: !doc.isPinned,
      updatedAt: DateTime.now(),
    ));
  }
}
