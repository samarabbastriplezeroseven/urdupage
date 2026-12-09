import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:uuid/uuid.dart';
import '../data/document_repository.dart';
import '../data/settings_repository.dart';
import '../models/rich_document.dart';
import '../services/export_service.dart';
import '../services/incoming_file_service.dart';
import '../theme/app_theme.dart';
import 'editor_screen.dart';
import 'pdf_preview_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  static const _uuid = Uuid();

  List<UrduDocument> _docs = const [];
  bool _loading = true;
  bool _pinnedOnly = false;
  DocumentSortBy _sortBy = DocumentSortBy.updatedDesc;
  StreamSubscription<IncomingFilePayload>? _incomingSub;

  @override
  void initState() {
    super.initState();
    _refresh();
    _initIncomingFiles();
  }

  Future<void> _initIncomingFiles() async {
    _incomingSub = IncomingFileService.stream.listen(_handleIncomingPayload);
    final initial = await IncomingFileService.consumeInitialFile();
    if (initial != null && mounted) {
      await _handleIncomingPayload(initial);
    }
  }

  Future<void> _handleIncomingPayload(IncomingFilePayload payload) async {
    try {
      final doc = ExportService.importFromBytes(payload.name, payload.bytes);
      await ref.read(documentRepositoryProvider).saveDocument(doc);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Opened "${payload.name}"')),
      );
      await _openEditor(doc);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open "${payload.name}": $e')),
      );
    }
  }

  @override
  void dispose() {
    _incomingSub?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final repo = ref.read(documentRepositoryProvider);
    final items = await repo.listDocuments(
      query: _searchCtrl.text,
      pinnedOnly: _pinnedOnly,
      sortBy: _sortBy,
    );
    if (!mounted) return;
    setState(() {
      _docs = items;
      _loading = false;
    });
  }

  Future<void> _openEditor(UrduDocument doc) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EditorScreen(initialDocument: doc)),
    );
    await _refresh();
  }

  Future<void> _createFromTemplate(UrduDocumentTemplate tpl) async {
    final settings = ref.read(settingsProvider);
    final repo = ref.read(documentRepositoryProvider);
    final doc = tpl.instantiate(_uuid.v4()).copyWith(
          paperTheme: settings.defaultPaper,
          defaultFontFamily:
              tpl.id == 'blank_urdu' ? settings.defaultFontFamily : tpl.defaultFont,
          defaultFontSize:
              tpl.id == 'blank_urdu' ? settings.defaultFontSize : tpl.defaultFontSize,
        );
    await repo.saveDocument(doc);
    if (!mounted) return;
    await _openEditor(doc);
  }

  Future<void> _showTemplateSheet() async {
    final picked = await showModalBottomSheet<UrduDocumentTemplate>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.72,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Row(
                    children: [
                      Icon(Icons.note_add_outlined, color: AppPalette.emerald),
                      SizedBox(width: 8),
                      Text(
                        'New Document • نیا صفحہ بنائیں',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: DocumentTemplates.all
                        .map((t) => ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppPalette.emeraldSoft,
                                foregroundColor: AppPalette.emerald,
                                child: Icon(t.marginTopMm >= 60
                                    ? Icons.gavel
                                    : Icons.edit_note),
                              ),
                              title: Row(
                                children: [
                                  Expanded(child: Text(t.title)),
                                  Text(
                                    t.urduTitle,
                                    textDirection: TextDirection.rtl,
                                    style: const TextStyle(
                                      fontFamily: AppFonts.notoNastaliq,
                                      fontSize: 15,
                                      color: AppPalette.emerald,
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: Text(t.subtitle),
                              onTap: () => Navigator.of(ctx).pop(t),
                            ))
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null) {
      await _createFromTemplate(picked);
    }
  }

  Future<void> _importFile() async {
    try {
      final doc = await ExportService.pickAndImportDocument();
      if (doc == null) return;
      await ref.read(documentRepositoryProvider).saveDocument(doc);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported "${doc.title}"')),
      );
      await _openEditor(doc);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import failed: $e')),
      );
    }
  }

  Future<void> _confirmDelete(UrduDocument doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Document?'),
        content: Text('Delete "${doc.title}" permanently from this device?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(documentRepositoryProvider).deleteDocument(doc.id);
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('MMM d, h:mm a');

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('UrduPage • اُردو پیج', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(
              'InPage (.inp / .B01) & Nastaliq Studio',
              style: TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Import .inp / .B01 / TXT / HTML / JSON',
            icon: const Icon(Icons.file_open_outlined),
            onPressed: _importFile,
          ),
          PopupMenuButton<DocumentSortBy>(
            tooltip: 'Sort Documents',
            icon: const Icon(Icons.sort),
            initialValue: _sortBy,
            onSelected: (v) {
              setState(() => _sortBy = v);
              _refresh();
            },
            itemBuilder: (_) => DocumentSortBy.values
                .map((s) => PopupMenuItem(value: s, child: Text(s.label)))
                .toList(),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => _refresh(),
                    decoration: InputDecoration(
                      hintText: 'Search Urdu or English documents...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchCtrl.clear();
                                _refresh();
                              },
                            ),
                      isDense: true,
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: const Text('Pinned'),
                  selected: _pinnedOnly,
                  onSelected: (v) {
                    setState(() => _pinnedOnly = v);
                    _refresh();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _docs.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.menu_book_outlined,
                                  size: 64, color: Colors.grey.withValues(alpha: 0.5)),
                              const SizedBox(height: 12),
                              const Text(
                                'No documents yet. Tap + New Page to start, or import any .inp / .B01 / TXT file.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _refresh,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 88),
                          itemCount: _docs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final doc = _docs[idx];
                            final preview = doc.plainText.trim().isEmpty
                                ? 'خالی صفحہ — لکھنے کے لیے کھولیں'
                                : doc.plainText.trim();
                            return Card(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _openEditor(doc),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          if (doc.isPinned)
                                            const Padding(
                                              padding: EdgeInsets.only(right: 6),
                                              child: Icon(Icons.push_pin,
                                                  size: 16, color: AppPalette.gold),
                                            ),
                                          Expanded(
                                            child: Text(
                                              doc.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            onSelected: (action) async {
                                              final repo =
                                                  ref.read(documentRepositoryProvider);
                                              switch (action) {
                                                case 'pin':
                                                  await repo.togglePin(doc.id);
                                                  await _refresh();
                                                case 'dup':
                                                  await repo.duplicateDocument(doc.id);
                                                  await _refresh();
                                                case 'inp':
                                                  await ExportService.shareAsInp(doc);
                                                case 'inp_b01':
                                                  await ExportService.shareAsInpAndB01(doc);
                                                case 'pdf':
                                                  if (!context.mounted) return;
                                                  await Navigator.of(context).push(
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          PdfPreviewScreen(document: doc),
                                                    ),
                                                  );
                                                case 'txt':
                                                  await ExportService.shareAsTxt(doc);
                                                case 'html':
                                                  await ExportService.shareAsHtml(doc);
                                                case 'del':
                                                  await _confirmDelete(doc);
                                              }
                                            },
                                            itemBuilder: (_) => [
                                              PopupMenuItem(
                                                value: 'pin',
                                                child: Text(doc.isPinned ? 'Unpin' : 'Pin to Top'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'dup',
                                                child: Text('Duplicate'),
                                              ),
                                              const PopupMenuDivider(),
                                              const PopupMenuItem(
                                                value: 'inp',
                                                child: Text('Export .inp (InPage PC)'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'inp_b01',
                                                child: Text('Export .inp + .B01 Backup'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'pdf',
                                                child: Text('PDF Preview & Print'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'txt',
                                                child: Text('Share TXT'),
                                              ),
                                              const PopupMenuItem(
                                                value: 'html',
                                                child: Text('Share HTML'),
                                              ),
                                              const PopupMenuDivider(),
                                              const PopupMenuItem(
                                                value: 'del',
                                                child: Text('Delete',
                                                    style: TextStyle(color: Colors.red)),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        preview,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textDirection:
                                            doc.isRtl ? TextDirection.rtl : TextDirection.ltr,
                                        textAlign: doc.isRtl ? TextAlign.right : TextAlign.left,
                                        style: TextStyle(
                                          fontFamily: doc.defaultFontFamily,
                                          fontSize: 15.5,
                                          height: 1.9,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withValues(alpha: 0.8),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppPalette.emeraldSoft,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '${AppFonts.byFamily(doc.defaultFontFamily).displayName} • ${doc.pageSize.id.toUpperCase()}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppPalette.emeraldDark,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${doc.wordCount} words',
                                            style: const TextStyle(fontSize: 11.5),
                                          ),
                                          const Spacer(),
                                          Text(
                                            df.format(doc.updatedAt),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withValues(alpha: 0.6),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showTemplateSheet,
        icon: const Icon(Icons.add),
        label: const Text('New Page'),
      ),
    );
  }
}
