import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/document_repository.dart';
import '../data/quran_repository.dart';
import '../data/settings_repository.dart';
import '../editor/rich_urdu_controller.dart';
import '../keyboards/keyboard_layouts.dart';
import '../keyboards/urdu_keyboard_widget.dart';
import '../models/rich_document.dart';
import '../services/export_service.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';
import 'page_setup_sheet.dart';
import 'pdf_preview_screen.dart';
import 'quran_picker_sheet.dart';

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, required this.initialDocument});

  final UrduDocument initialDocument;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  late UrduDocument _doc;
  late RichUrduTextController _controller;
  final FocusNode _focusNode = FocusNode();
  final TextEditingController _findCtrl = TextEditingController();
  final TextEditingController _replaceCtrl = TextEditingController();

  late KeyboardLayoutKind _keyboardLayout;
  bool _useBuiltInKeyboard = true;
  bool _keyboardVisible = true;
  bool _showFindReplace = false;
  double _zoomFactor = 1.0;
  bool _saving = false;
  bool _hasUnsavedChanges = false;
  Timer? _autoSaveTimer;

  @override
  void initState() {
    super.initState();
    _doc = widget.initialDocument;
    final settings = ref.read(settingsProvider);
    _keyboardLayout = settings.defaultKeyboard;
    _useBuiltInKeyboard = settings.useBuiltInKeyboardByDefault;

    _controller = RichUrduTextController(
      text: _doc.plainText,
      initialRuns: _doc.runs,
      defaultFontFamily: _doc.defaultFontFamily,
      defaultFontSize: _doc.defaultFontSize,
      defaultColor: _doc.paperTheme.foreground,
      defaultLineHeight: _doc.lineHeight,
      defaultLetterSpacing: _doc.letterSpacing,
    )..addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _findCtrl.dispose();
    _replaceCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    _scheduleSave();
    if (mounted) setState(() {});
  }

  void _scheduleSave() {
    _hasUnsavedChanges = true;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 1100), _saveNow);
  }

  UrduDocument _buildUpdatedDoc() {
    return _doc.copyWith(
      plainText: _controller.text,
      runsJson: TextStyleRun.encodeList(_controller.runs),
      updatedAt: DateTime.now(),
    );
  }

  Future<void> _saveNow() async {
    _autoSaveTimer?.cancel();
    if (!_hasUnsavedChanges) return;
    _doc = _buildUpdatedDoc();
    if (mounted) setState(() => _saving = true);
    await ref.read(documentRepositoryProvider).saveDocument(_doc);
    // Keep an automatic .B01 InPage backup copy on disk.
    try {
      await ExportService.saveLocalB01Backup(_doc);
    } catch (_) {}
    _hasUnsavedChanges = false;
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _restoreB01Backup() async {
    final restored = await ExportService.loadLocalB01Backup(_buildUpdatedDoc());
    if (!mounted) return;
    if (restored == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No .B01 backup found for this document yet.')),
      );
      return;
    }
    _controller.text = restored.plainText;
    _doc = restored;
    _scheduleSave();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Restored text from local .B01 backup.')),
    );
  }

  Future<void> _renameTitle() async {
    final titleCtrl = TextEditingController(text: _doc.title);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Document Title'),
        content: TextField(
          controller: titleCtrl,
          autofocus: true,
          textDirection: _doc.isRtl ? TextDirection.rtl : TextDirection.ltr,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Enter document title...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(titleCtrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    titleCtrl.dispose();
    if (updated != null && updated.isNotEmpty) {
      setState(() {
        _doc = _doc.copyWith(title: updated);
      });
      _scheduleSave();
    }
  }

  void _toggleKeyboardMode() {
    setState(() {
      _useBuiltInKeyboard = !_useBuiltInKeyboard;
      _keyboardVisible = _useBuiltInKeyboard;
    });
    _focusNode.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  Future<void> _openPageSetup() async {
    final updated = await showModalBottomSheet<UrduDocument>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PageSetupSheet(document: _buildUpdatedDoc()),
    );
    if (updated != null) {
      setState(() => _doc = updated);
      _scheduleSave();
    }
  }

  Future<void> _showSpacingSheet() async {
    var lineH = _doc.lineHeight;
    var charSp = _doc.letterSpacing;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Line & Character Spacing',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Text('Line Height: ${lineH.toStringAsFixed(2)}x'),
                Slider(
                  value: lineH.clamp(1.2, 3.2),
                  min: 1.2,
                  max: 3.2,
                  divisions: 20,
                  onChanged: (v) {
                    setLocal(() => lineH = v);
                    setState(() => _doc = _doc.copyWith(lineHeight: v));
                    _controller.updateDefaults(lineHeight: v);
                    _scheduleSave();
                  },
                ),
                Text('Character Spacing: ${charSp.toStringAsFixed(1)} pt'),
                Slider(
                  value: charSp.clamp(-1.0, 6.0),
                  min: -1.0,
                  max: 6.0,
                  divisions: 14,
                  onChanged: (v) {
                    setLocal(() => charSp = v);
                    setState(() => _doc = _doc.copyWith(letterSpacing: v));
                    _controller.updateDefaults(letterSpacing: v);
                    _scheduleSave();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _findNext() {
    final q = _findCtrl.text;
    if (q.isEmpty) return;
    final text = _controller.text;
    final startFrom = _controller.selection.isValid ? _controller.selection.end : 0;
    var idx = text.indexOf(q, startFrom.clamp(0, text.length));
    if (idx == -1 && startFrom > 0) {
      idx = text.indexOf(q);
    }
    if (idx != -1) {
      _controller.selection = TextSelection(baseOffset: idx, extentOffset: idx + q.length);
      _focusNode.requestFocus();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"$q" not found')),
      );
    }
  }

  void _replaceCurrent() {
    final q = _findCtrl.text;
    if (q.isEmpty) return;
    final sel = _controller.selection;
    if (sel.isValid &&
        !sel.isCollapsed &&
        _controller.text.substring(sel.start, sel.end) == q) {
      _controller.insertTextAtCursor(_replaceCtrl.text);
    }
    _findNext();
  }

  void _replaceAll() {
    final q = _findCtrl.text;
    if (q.isEmpty) return;
    final text = _controller.text;
    if (!text.contains(q)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"$q" not found')),
      );
      return;
    }
    var count = 0;
    var idx = 0;
    while ((idx = _controller.text.indexOf(q, idx)) != -1) {
      _controller.selection = TextSelection(baseOffset: idx, extentOffset: idx + q.length);
      _controller.insertTextAtCursor(_replaceCtrl.text);
      idx += _replaceCtrl.text.length;
      count++;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Replaced $count occurrence(s)')),
    );
  }

  Future<void> _openQuranPicker() async {
    final result = await showModalBottomSheet<QuranInsertionResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const QuranPickerSheet(),
    );
    if (result == null) return;

    final insertText =
        (_controller.text.isEmpty || _controller.text.endsWith('\n'))
            ? result.text
            : '\n${result.text}';

    final styleOverride = result.format == QuranInsertFormat.urduOnly
        ? null
        : const TextStyleRun(
            start: 0,
            end: 0,
            fontFamily: AppFonts.amiri,
            colorValue: 0xFF0D5C46,
          );

    _controller.insertTextAtCursor(insertText, overrideStyle: styleOverride);
  }

  Future<void> _toggleVoiceDictation() async {
    final settings = ref.read(settingsProvider);
    final voiceCtrl = ref.read(voiceControllerProvider.notifier);
    await voiceCtrl.startListening(
      localeId: settings.voiceLocale,
      onFinalResult: (spoken) {
        final needsSpace = _controller.selection.isValid &&
            _controller.selection.start > 0 &&
            !_controller.text
                .substring(0, _controller.selection.start)
                .endsWith(' ') &&
            !_controller.text
                .substring(0, _controller.selection.start)
                .endsWith('\n');
        _controller.insertTextAtCursor(needsSpace ? ' $spoken' : spoken);
      },
    );
  }

  Future<void> _toggleReadAloud() async {
    final settings = ref.read(settingsProvider);
    final sel = _controller.selection;
    final textToRead = (sel.isValid && !sel.isCollapsed)
        ? _controller.text.substring(sel.start, sel.end)
        : _controller.text;
    await ref.read(voiceControllerProvider.notifier).toggleSpeak(
          text: textToRead,
          localeId: settings.voiceLocale,
          speechRate: settings.ttsRate,
        );
  }

  Future<void> _showColorPicker({required bool isHighlight}) async {
    final swatches = isHighlight
        ? AppPalette.highlightSwatches
        : AppPalette.textColorSwatches.map<int?>((e) => e).toList();

    final picked = await showModalBottomSheet<int?>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isHighlight ? 'Highlight Color' : 'Text Ink Color',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  if (!isHighlight)
                    InkWell(
                      onTap: () => Navigator.of(ctx).pop(-1),
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.grey),
                        ),
                        child: const Icon(Icons.format_color_reset, size: 20),
                      ),
                    ),
                  ...swatches.map((colorInt) {
                    if (colorInt == null) {
                      return InkWell(
                        onTap: () => Navigator.of(ctx).pop(-1),
                        child: Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.grey),
                          ),
                          child: const Icon(Icons.block, size: 20),
                        ),
                      );
                    }
                    return InkWell(
                      onTap: () => Navigator.of(ctx).pop(colorInt),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Color(colorInt),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.black26, width: 1.5),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (picked == null) return;
    if (isHighlight) {
      _controller.applyBackgroundColor(picked == -1 ? null : picked);
    } else {
      _controller.applyTextColor(picked == -1 ? null : picked);
    }
  }

  Future<void> _showPaperPicker() async {
    final chosen = await showModalBottomSheet<PaperTheme>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: PaperTheme.values.map((p) {
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: p.background,
                child: Icon(Icons.article_outlined, color: p.foreground),
              ),
              title: Text('${p.label} (${p.urduLabel})'),
              trailing: _doc.paperTheme == p ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(ctx).pop(p),
            );
          }).toList(),
        ),
      ),
    );
    if (chosen != null) {
      setState(() {
        _doc = _doc.copyWith(paperTheme: chosen);
      });
      _controller.updateDefaults(color: chosen.foreground);
      _scheduleSave();
    }
  }

  @override
  Widget build(BuildContext context) {
    final voice = ref.watch(voiceControllerProvider);
    ref.listen<VoiceState>(voiceControllerProvider, (prev, next) {
      if (next.errorMessage != null && next.errorMessage != prev?.errorMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.errorMessage!)),
        );
        ref.read(voiceControllerProvider.notifier).clearError();
      }
    });

    final currentDoc = _buildUpdatedDoc();
    final active = _controller.activeStyle;
    final activeFont = active.fontFamily ?? _doc.defaultFontFamily;
    final activeSize = active.fontSize ?? _doc.defaultFontSize;

    final matchCount = _findCtrl.text.isEmpty
        ? 0
        : _findCtrl.text.allMatches(_controller.text).length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _saveNow();
        if (context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: InkWell(
            onTap: _renameTitle,
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    _doc.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.edit, size: 15, color: Colors.white70),
              ],
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Undo',
              icon: const Icon(Icons.undo),
              onPressed: _controller.canUndo ? _controller.undo : null,
            ),
            IconButton(
              tooltip: 'Redo',
              icon: const Icon(Icons.redo),
              onPressed: _controller.canRedo ? _controller.redo : null,
            ),
            IconButton(
              tooltip: voice.isListening ? 'Stop Dictation' : 'Voice Typing',
              icon: Icon(
                voice.isListening ? Icons.mic : Icons.mic_none,
                color: voice.isListening ? Colors.amberAccent : Colors.white,
              ),
              onPressed: _toggleVoiceDictation,
            ),
            IconButton(
              tooltip: voice.isSpeaking ? 'Stop Reading' : 'Read Aloud',
              icon: Icon(
                voice.isSpeaking ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
                color: voice.isSpeaking ? Colors.amberAccent : Colors.white,
              ),
              onPressed: _toggleReadAloud,
            ),
            IconButton(
              tooltip: 'Insert Quranic Ayahs',
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: _openQuranPicker,
            ),
            PopupMenuButton<String>(
              onSelected: (action) async {
                await _saveNow();
                if (!context.mounted) return;
                switch (action) {
                  case 'inp':
                    await ExportService.shareAsInp(currentDoc);
                  case 'inp_b01':
                    await ExportService.shareAsInpAndB01(currentDoc);
                  case 'restore_b01':
                    await _restoreB01Backup();
                  case 'pdf':
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PdfPreviewScreen(document: currentDoc),
                      ),
                    );
                  case 'share_pdf':
                    await ExportService.shareAsPdf(currentDoc);
                  case 'share_txt':
                    await ExportService.shareAsTxt(currentDoc);
                  case 'share_html':
                    await ExportService.shareAsHtml(currentDoc);
                  case 'page_setup':
                    await _openPageSetup();
                  case 'find':
                    setState(() => _showFindReplace = !_showFindReplace);
                  case 'sig_block':
                    _controller.insertTextAtCursor(
                      '\n${DocumentTemplates.stampPaperSignatureBlock}',
                    );
                  case 'paper':
                    await _showPaperPicker();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'inp', child: Text('Export .inp (InPage PC)')),
                PopupMenuItem(value: 'inp_b01', child: Text('Export .inp + .B01 Backup')),
                PopupMenuItem(value: 'restore_b01', child: Text('Restore Local .B01 Backup')),
                PopupMenuDivider(),
                PopupMenuItem(value: 'pdf', child: Text('PDF Preview & Print')),
                PopupMenuItem(value: 'share_pdf', child: Text('Share PDF')),
                PopupMenuItem(value: 'share_txt', child: Text('Share TXT')),
                PopupMenuItem(value: 'share_html', child: Text('Share HTML')),
                PopupMenuDivider(),
                PopupMenuItem(value: 'page_setup', child: Text('Page Setup (Legal / Margins / Border)')),
                PopupMenuItem(value: 'find', child: Text('Find & Replace')),
                PopupMenuItem(value: 'sig_block', child: Text('Insert Witness Signature Block')),
                PopupMenuItem(value: 'paper', child: Text('Paper Background')),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            // PC-inspired formatting ribbon
            Container(
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: activeFont,
                        isDense: true,
                        items: AppFonts.options
                            .map((f) => DropdownMenuItem(
                                  value: f.family,
                                  child: Text(f.displayName, style: const TextStyle(fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: (family) {
                          if (family == null) return;
                          if (_controller.selection.isCollapsed) {
                            setState(() {
                              _doc = _doc.copyWith(
                                defaultFontFamily: family,
                                lineHeight: AppFonts.recommendedHeight(family),
                              );
                            });
                            _controller.updateDefaults(
                              fontFamily: family,
                              lineHeight: AppFonts.recommendedHeight(family),
                            );
                            _scheduleSave();
                          } else {
                            _controller.applyFontFamily(family);
                          }
                        },
                      ),
                    ),
                    const VerticalDivider(width: 10),
                    IconButton(
                      tooltip: 'Decrease Font Size',
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        final nextSize = (activeSize - 2).clamp(12.0, 48.0);
                        if (_controller.selection.isCollapsed) {
                          setState(() => _doc = _doc.copyWith(defaultFontSize: nextSize));
                          _controller.updateDefaults(fontSize: nextSize);
                          _scheduleSave();
                        } else {
                          _controller.applyFontSize(nextSize);
                        }
                      },
                    ),
                    Text('${activeSize.round()}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    IconButton(
                      tooltip: 'Increase Font Size',
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        final nextSize = (activeSize + 2).clamp(12.0, 48.0);
                        if (_controller.selection.isCollapsed) {
                          setState(() => _doc = _doc.copyWith(defaultFontSize: nextSize));
                          _controller.updateDefaults(fontSize: nextSize);
                          _scheduleSave();
                        } else {
                          _controller.applyFontSize(nextSize);
                        }
                      },
                    ),
                    const VerticalDivider(width: 10),
                    _toolToggle(
                      icon: Icons.format_bold,
                      active: active.bold,
                      tooltip: 'Bold',
                      onTap: _controller.toggleBold,
                    ),
                    _toolToggle(
                      icon: Icons.format_italic,
                      active: active.italic,
                      tooltip: 'Italic',
                      onTap: _controller.toggleItalic,
                    ),
                    _toolToggle(
                      icon: Icons.format_underlined,
                      active: active.underline,
                      tooltip: 'Underline',
                      onTap: _controller.toggleUnderline,
                    ),
                    IconButton(
                      tooltip: 'Text Color',
                      icon: Icon(
                        Icons.format_color_text,
                        size: 20,
                        color: active.colorValue != null ? Color(active.colorValue!) : null,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _showColorPicker(isHighlight: false),
                    ),
                    IconButton(
                      tooltip: 'Highlight Color',
                      icon: const Icon(Icons.border_color_outlined, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _showColorPicker(isHighlight: true),
                    ),
                    const VerticalDivider(width: 10),
                    IconButton(
                      tooltip: 'Cycle Alignment (${_doc.textAlign.label})',
                      icon: Icon(switch (_doc.textAlign) {
                        DocumentTextAlign.right => Icons.format_align_right,
                        DocumentTextAlign.center => Icons.format_align_center,
                        DocumentTextAlign.left => Icons.format_align_left,
                        DocumentTextAlign.justify => Icons.format_align_justify,
                      }),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        final values = DocumentTextAlign.values;
                        final next = values[(_doc.textAlign.index + 1) % values.length];
                        setState(() => _doc = _doc.copyWith(textAlign: next));
                        _scheduleSave();
                      },
                    ),
                    IconButton(
                      tooltip: 'Line & Character Spacing',
                      icon: const Icon(Icons.format_line_spacing, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: _showSpacingSheet,
                    ),
                    IconButton(
                      tooltip: 'Page Setup (${_doc.pageSize.id.toUpperCase()})',
                      icon: const Icon(Icons.auto_stories_outlined, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: _openPageSetup,
                    ),
                    IconButton(
                      tooltip: 'Find & Replace',
                      icon: Icon(
                        Icons.find_replace,
                        size: 20,
                        color: _showFindReplace ? AppPalette.emerald : null,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _showFindReplace = !_showFindReplace),
                    ),
                    PopupMenuButton<double>(
                      tooltip: 'Zoom (${(_zoomFactor * 100).round()}%)',
                      initialValue: _zoomFactor,
                      onSelected: (z) => setState(() => _zoomFactor = z),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 0.75, child: Text('Zoom 75%')),
                        PopupMenuItem(value: 1.0, child: Text('Zoom 100%')),
                        PopupMenuItem(value: 1.25, child: Text('Zoom 125%')),
                        PopupMenuItem(value: 1.5, child: Text('Zoom 150%')),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                        child: Text(
                          '${(_zoomFactor * 100).round()}%',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () {
                        setState(() {
                          _doc = _doc.copyWith(
                            isRtl: !_doc.isRtl,
                            textAlign: !_doc.isRtl
                                ? DocumentTextAlign.right
                                : DocumentTextAlign.left,
                          );
                        });
                        _scheduleSave();
                      },
                      child: Text(
                        _doc.isRtl ? 'RTL' : 'LTR',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                    IconButton(
                      tooltip: _useBuiltInKeyboard
                          ? 'Built-in Keyboard Active (Tap for Android Keyboard)'
                          : 'System Keyboard Active (Tap for Built-in Urdu Keyboard)',
                      icon: Icon(
                        _useBuiltInKeyboard ? Icons.keyboard : Icons.keyboard_alt_outlined,
                        color: _useBuiltInKeyboard ? AppPalette.emerald : null,
                        size: 20,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: _toggleKeyboardMode,
                    ),
                  ],
                ),
              ),
            ),

            if (_showFindReplace)
              Container(
                color: AppPalette.emeraldSoft.withValues(alpha: 0.45),
                padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _findCtrl,
                            onChanged: (_) => setState(() {}),
                            textDirection: _doc.isRtl ? TextDirection.rtl : TextDirection.ltr,
                            decoration: InputDecoration(
                              hintText: 'Find...',
                              suffixText: _findCtrl.text.isEmpty ? null : '$matchCount',
                              isDense: true,
                              filled: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _replaceCtrl,
                            textDirection: _doc.isRtl ? TextDirection.rtl : TextDirection.ltr,
                            decoration: const InputDecoration(
                              hintText: 'Replace with...',
                              isDense: true,
                              filled: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close Find & Replace',
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => setState(() => _showFindReplace = false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(onPressed: _findNext, child: const Text('Find Next')),
                        TextButton(onPressed: _replaceCurrent, child: const Text('Replace')),
                        TextButton(onPressed: _replaceAll, child: const Text('Replace All')),
                      ],
                    ),
                  ],
                ),
              ),

            if (_doc.marginTopMm >= 60)
              Container(
                width: double.infinity,
                color: AppPalette.goldSoft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Text(
                  'Stamp Paper Mode (${_doc.pageSize.id.toUpperCase()}) • ${(_doc.marginTopMm / 25.4).toStringAsFixed(1)}″ top space reserved in PDF/Print',
                  style: const TextStyle(fontSize: 11.5, color: AppPalette.inkDark),
                ),
              ),

            if (voice.isListening)
              Container(
                width: double.infinity,
                color: AppPalette.goldSoft,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Row(
                  children: [
                    const Icon(Icons.graphic_eq, color: AppPalette.emerald, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        voice.interimWords.isEmpty
                            ? 'Listening... speak in Urdu, Arabic, or English'
                            : voice.interimWords,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: AppPalette.inkDark),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.read(voiceControllerProvider.notifier).stopListening(),
                      child: const Text('Stop'),
                    ),
                  ],
                ),
              ),

            // Editor paper canvas
            Expanded(
              child: Container(
                color: _doc.paperTheme.background,
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  readOnly: _useBuiltInKeyboard,
                  showCursor: true,
                  enableInteractiveSelection: true,
                  maxLines: null,
                  expands: true,
                  textDirection: _doc.isRtl ? TextDirection.rtl : TextDirection.ltr,
                  textAlign: _doc.textAlign.flutterAlign,
                  textAlignVertical: TextAlignVertical.top,
                  style: TextStyle(
                    fontFamily: _doc.defaultFontFamily,
                    fontSize: _doc.defaultFontSize * _zoomFactor,
                    height: _doc.lineHeight,
                    letterSpacing: _doc.letterSpacing == 0 ? null : _doc.letterSpacing,
                    color: _doc.paperTheme.foreground,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                    hintText: _doc.isRtl
                        ? 'یہاں اردو، عربی، پشتو یا سنڌي تحریر لکھیں...'
                        : 'Start typing here...',
                    hintTextDirection: _doc.isRtl ? TextDirection.rtl : TextDirection.ltr,
                    hintStyle: TextStyle(
                      color: _doc.paperTheme.foreground.withValues(alpha: 0.35),
                    ),
                  ),
                  onTap: () {
                    if (_useBuiltInKeyboard && !_keyboardVisible) {
                      setState(() => _keyboardVisible = true);
                    }
                  },
                ),
              ),
            ),

            // Live status strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                border: Border(
                  top: BorderSide(color: Colors.black.withValues(alpha: 0.07)),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    '${currentDoc.wordCount} words • ${currentDoc.characterCount} chars • ${_doc.pageSize.id.toUpperCase()}${_doc.columnCount == 2 ? ' (2-Col)' : ''}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  const Spacer(),
                  if (_useBuiltInKeyboard && !_keyboardVisible)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.keyboard, size: 16),
                      label: const Text('Show Keyboard', style: TextStyle(fontSize: 11.5)),
                      onPressed: () => setState(() => _keyboardVisible = true),
                    )
                  else
                    Text(
                      _saving
                          ? 'Saving + .B01...'
                          : (_hasUnsavedChanges ? 'Edited' : 'Saved (.B01 backup)'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                ],
              ),
            ),

            if (_useBuiltInKeyboard && _keyboardVisible)
              UrduKeyboardWidget(
                layout: _keyboardLayout,
                onLayoutChanged: (next) {
                  setState(() => _keyboardLayout = next);
                },
                onInsertText: (ch) => _controller.insertTextAtCursor(ch),
                onBackspace: _controller.backspaceAtCursor,
                onSwitchToSystemKeyboard: _toggleKeyboardMode,
                onHideKeyboard: () => setState(() => _keyboardVisible = false),
              ),
          ],
        ),
      ),
    );
  }

  Widget _toolToggle({
    required IconData icon,
    required bool active,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      icon: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: active ? AppPalette.emeraldSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(
          icon,
          size: 20,
          color: active ? AppPalette.emerald : null,
        ),
      ),
      onPressed: onTap,
    );
  }
}
