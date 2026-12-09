import 'package:flutter/material.dart';
import '../models/rich_document.dart';
import '../theme/app_theme.dart';

class _HistoryEntry {
  const _HistoryEntry({
    required this.text,
    required this.selection,
    required this.runs,
  });

  final String text;
  final TextSelection selection;
  final List<TextStyleRun> runs;
}

/// Rich-text controller supporting inline formatting spans, active typing style,
/// programmatic cursor editing (for built-in Urdu keyboards / voice / Quran picker),
/// and 50-step Undo/Redo history.
class RichUrduTextController extends TextEditingController {
  RichUrduTextController({
    super.text,
    List<TextStyleRun> initialRuns = const [],
    this.defaultFontFamily = AppFonts.notoNastaliq,
    this.defaultFontSize = 22.0,
    this.defaultColor = AppPalette.inkDark,
    this.defaultLineHeight = 2.25,
    this.defaultLetterSpacing = 0.0,
  }) : _runs = TextStyleRun.normalize(initialRuns, (text ?? '').length) {
    _pushInitialSnapshot();
  }

  String defaultFontFamily;
  double defaultFontSize;
  Color defaultColor;
  double defaultLineHeight;
  double defaultLetterSpacing;

  List<TextStyleRun> _runs;
  TextStyleRun _activeStyle = const TextStyleRun(start: 0, end: 0);
  bool _internalUpdate = false;

  final List<_HistoryEntry> _undoStack = [];
  final List<_HistoryEntry> _redoStack = [];
  static const int maxHistory = 50;

  List<TextStyleRun> get runs => List.unmodifiable(_runs);
  TextStyleRun get activeStyle => _activeStyle;
  bool get canUndo => _undoStack.length > 1;
  bool get canRedo => _redoStack.isNotEmpty;

  void _pushInitialSnapshot() {
    _undoStack
      ..clear()
      ..add(_HistoryEntry(
        text: text,
        selection: selection,
        runs: List<TextStyleRun>.from(_runs),
      ));
  }

  void _recordSnapshot() {
    final current = _HistoryEntry(
      text: text,
      selection: selection,
      runs: List<TextStyleRun>.from(_runs),
    );
    if (_undoStack.isNotEmpty) {
      final top = _undoStack.last;
      if (top.text == current.text &&
          top.runs.length == current.runs.length &&
          TextStyleRun.encodeList(top.runs) == TextStyleRun.encodeList(current.runs)) {
        return;
      }
    }
    _undoStack.add(current);
    if (_undoStack.length > maxHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  /// Syncs active typing style to the character immediately preceding the cursor
  /// when the user moves the selection without typing.
  void syncActiveStyleToSelection() {
    if (!selection.isValid) return;
    final probe = selection.isCollapsed
        ? (selection.baseOffset > 0 ? selection.baseOffset - 1 : 0)
        : selection.start;
    if (text.isEmpty) return;

    TextStyleRun? found;
    for (final run in _runs) {
      if (probe >= run.start && probe < run.end) {
        found = run;
        break;
      }
    }
    _activeStyle = found != null
        ? found.copyWith(start: 0, end: 0)
        : const TextStyleRun(start: 0, end: 0);
  }

  @override
  set value(TextEditingValue newValue) {
    if (_internalUpdate) {
      super.value = newValue;
      return;
    }

    final oldText = value.text;
    final newText = newValue.text;
    if (oldText != newText) {
      _runs = _adjustRunsForTextDiff(
        oldRuns: _runs,
        oldText: oldText,
        newText: newText,
        insertStyle: _activeStyle,
      );
      super.value = newValue;
      _recordSnapshot();
    } else {
      super.value = newValue;
      syncActiveStyleToSelection();
    }
  }

  /// Replaces the current selection (or inserts at cursor) with [inserted] text.
  /// Optionally applies [overrideStyle] to the newly inserted range.
  void insertTextAtCursor(String inserted, {TextStyleRun? overrideStyle}) {
    if (inserted.isEmpty) return;
    final currentSel = selection;
    final start = currentSel.isValid ? currentSel.start.clamp(0, text.length) : text.length;
    final end = currentSel.isValid ? currentSel.end.clamp(0, text.length) : text.length;

    final updatedText = text.replaceRange(start, end, inserted);
    final styleForNew = overrideStyle ?? _activeStyle;

    var nextRuns = _spliceRuns(
      runs: _runs,
      replaceStart: start,
      replaceEnd: end,
      insertedLen: inserted.length,
      insertedStyle: styleForNew,
    );
    nextRuns = TextStyleRun.normalize(nextRuns, updatedText.length);

    _internalUpdate = true;
    _runs = nextRuns;
    super.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: start + inserted.length),
    );
    _internalUpdate = false;
    _recordSnapshot();
    notifyListeners();
  }

  /// Deletes the selected range or 1 UTF-16 code unit (or surrogate pair) before the cursor.
  void backspaceAtCursor() {
    if (text.isEmpty) return;
    final sel = selection;
    if (!sel.isValid) {
      final delStart = text.length - 1;
      _deleteRange(delStart, text.length);
      return;
    }
    if (!sel.isCollapsed) {
      _deleteRange(sel.start, sel.end);
      return;
    }
    if (sel.baseOffset <= 0) return;

    var delStart = sel.baseOffset - 1;
    // Handle UTF-16 surrogate pairs safely.
    if (delStart > 0 && _isLowSurrogate(text.codeUnitAt(delStart))) {
      delStart -= 1;
    }
    _deleteRange(delStart, sel.baseOffset);
  }

  bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;

  void _deleteRange(int start, int end) {
    final s = start.clamp(0, text.length);
    final e = end.clamp(0, text.length);
    if (e <= s) return;

    final updatedText = text.replaceRange(s, e, '');
    final nextRuns = TextStyleRun.normalize(
      _spliceRuns(
        runs: _runs,
        replaceStart: s,
        replaceEnd: e,
        insertedLen: 0,
        insertedStyle: const TextStyleRun(start: 0, end: 0),
      ),
      updatedText.length,
    );

    _internalUpdate = true;
    _runs = nextRuns;
    super.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: s),
    );
    _internalUpdate = false;
    _recordSnapshot();
    notifyListeners();
  }

  void toggleBold() => _applyStyleTransform((r) => r.copyWith(bold: !r.bold),
      toggleCheck: (r) => r.bold);

  void toggleItalic() => _applyStyleTransform((r) => r.copyWith(italic: !r.italic),
      toggleCheck: (r) => r.italic);

  void toggleUnderline() =>
      _applyStyleTransform((r) => r.copyWith(underline: !r.underline),
          toggleCheck: (r) => r.underline);

  void applyFontFamily(String family) {
    _applyStyleTransform(
      (r) => r.copyWith(fontFamily: family),
    );
  }

  void applyFontSize(double size) {
    _applyStyleTransform(
      (r) => r.copyWith(fontSize: size),
    );
  }

  void applyTextColor(int? argb) {
    _applyStyleTransform(
      (r) => argb == null ? r.copyWith(clearColor: true) : r.copyWith(colorValue: argb),
    );
  }

  void applyBackgroundColor(int? argb) {
    _applyStyleTransform(
      (r) => argb == null ? r.copyWith(clearBgColor: true) : r.copyWith(bgColorValue: argb),
    );
  }

  void _applyStyleTransform(
    TextStyleRun Function(TextStyleRun current) transform, {
    bool Function(TextStyleRun r)? toggleCheck,
  }) {
    final sel = selection;
    if (!sel.isValid || sel.isCollapsed) {
      _activeStyle = transform(_activeStyle);
      notifyListeners();
      return;
    }

    final s = sel.start.clamp(0, text.length);
    final e = sel.end.clamp(0, text.length);
    if (e <= s) return;

    // If toggling a boolean style, turn OFF only if the entire selection already has it ON.
    bool? forcedTarget;
    if (toggleCheck != null) {
      final covered = _isRangeFullyFlagged(s, e, toggleCheck);
      forcedTarget = !covered;
    }

    final splitRuns = _splitRunsAt(s, e);
    final updated = <TextStyleRun>[];
    var cursor = s;

    // Fill gaps and update existing segments inside [s, e).
    final inside = splitRuns.where((r) => r.start >= s && r.end <= e).toList()
      ..sort((a, b) => a.start.compareTo(b.start));

    for (final seg in inside) {
      if (seg.start > cursor) {
        final baseGap = TextStyleRun(start: cursor, end: seg.start);
        final nextGap = forcedTarget != null
            ? _setFlag(baseGap, toggleCheck!, forcedTarget, transform)
            : transform(baseGap);
        if (!nextGap.isEmptyStyle) updated.add(nextGap);
      }
      final nextSeg = forcedTarget != null
          ? _setFlag(seg, toggleCheck!, forcedTarget, transform)
          : transform(seg);
      if (!nextSeg.isEmptyStyle) updated.add(nextSeg);
      cursor = seg.end;
    }
    if (cursor < e) {
      final tail = TextStyleRun(start: cursor, end: e);
      final nextTail = forcedTarget != null
          ? _setFlag(tail, toggleCheck!, forcedTarget, transform)
          : transform(tail);
      if (!nextTail.isEmptyStyle) updated.add(nextTail);
    }

    final outside = splitRuns.where((r) => r.end <= s || r.start >= e);
    _runs = TextStyleRun.normalize([...outside, ...updated], text.length);
    _activeStyle = transform(_activeStyle);
    _recordSnapshot();
    notifyListeners();
  }

  TextStyleRun _setFlag(
    TextStyleRun run,
    bool Function(TextStyleRun) check,
    bool target,
    TextStyleRun Function(TextStyleRun) transform,
  ) {
    return check(run) == target ? run : transform(run);
  }

  bool _isRangeFullyFlagged(int s, int e, bool Function(TextStyleRun) check) {
    var covered = s;
    final sorted = List<TextStyleRun>.from(_runs)..sort((a, b) => a.start.compareTo(b.start));
    for (final r in sorted) {
      if (r.end <= s || r.start >= e) continue;
      if (!check(r)) continue;
      final segS = r.start < s ? s : r.start;
      final segE = r.end > e ? e : r.end;
      if (segS > covered) return false;
      if (segE > covered) covered = segE;
    }
    return covered >= e;
  }

  List<TextStyleRun> _splitRunsAt(int s, int e) {
    final result = <TextStyleRun>[];
    for (final r in _runs) {
      if (r.end <= s || r.start >= e) {
        result.add(r);
        continue;
      }
      if (r.start < s) {
        result.add(r.copyWith(end: s));
      }
      final midS = r.start > s ? r.start : s;
      final midE = r.end < e ? r.end : e;
      if (midE > midS) {
        result.add(r.copyWith(start: midS, end: midE));
      }
      if (r.end > e) {
        result.add(r.copyWith(start: e));
      }
    }
    return result;
  }

  void undo() {
    if (!canUndo) return;
    final current = _undoStack.removeLast();
    _redoStack.add(current);
    final prev = _undoStack.last;
    _restoreSnapshot(prev);
  }

  void redo() {
    if (!canRedo) return;
    final next = _redoStack.removeLast();
    _undoStack.add(next);
    _restoreSnapshot(next);
  }

  void _restoreSnapshot(_HistoryEntry entry) {
    _internalUpdate = true;
    _runs = List<TextStyleRun>.from(entry.runs);
    super.value = TextEditingValue(
      text: entry.text,
      selection: entry.selection,
    );
    _internalUpdate = false;
    syncActiveStyleToSelection();
    notifyListeners();
  }

  void updateDefaults({
    String? fontFamily,
    double? fontSize,
    Color? color,
    double? lineHeight,
    double? letterSpacing,
  }) {
    if (fontFamily != null) defaultFontFamily = fontFamily;
    if (fontSize != null) defaultFontSize = fontSize;
    if (color != null) defaultColor = color;
    if (lineHeight != null) defaultLineHeight = lineHeight;
    if (letterSpacing != null) defaultLetterSpacing = letterSpacing;
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final baseStyle = (style ?? const TextStyle()).copyWith(
      fontFamily: defaultFontFamily,
      fontSize: defaultFontSize,
      color: defaultColor,
      height: defaultLineHeight,
      letterSpacing: defaultLetterSpacing == 0 ? null : defaultLetterSpacing,
    );

    if (text.isEmpty || _runs.isEmpty) {
      return TextSpan(style: baseStyle, text: text);
    }

    final children = <InlineSpan>[];
    var cursor = 0;

    for (final run in _runs) {
      final s = run.start.clamp(0, text.length);
      final e = run.end.clamp(0, text.length);
      if (s > cursor) {
        children.add(TextSpan(text: text.substring(cursor, s)));
      }
      if (e > s) {
        children.add(
          TextSpan(
            text: text.substring(s, e),
            style: run.toTextStyle(baseStyle),
          ),
        );
      }
      if (e > cursor) cursor = e;
    }
    if (cursor < text.length) {
      children.add(TextSpan(text: text.substring(cursor)));
    }

    return TextSpan(style: baseStyle, children: children);
  }

  static List<TextStyleRun> _adjustRunsForTextDiff({
    required List<TextStyleRun> oldRuns,
    required String oldText,
    required String newText,
    required TextStyleRun insertStyle,
  }) {
    var prefix = 0;
    final minLen = oldText.length < newText.length ? oldText.length : newText.length;
    while (prefix < minLen && oldText.codeUnitAt(prefix) == newText.codeUnitAt(prefix)) {
      prefix++;
    }

    var oldSuffix = oldText.length;
    var newSuffix = newText.length;
    while (oldSuffix > prefix &&
        newSuffix > prefix &&
        oldText.codeUnitAt(oldSuffix - 1) == newText.codeUnitAt(newSuffix - 1)) {
      oldSuffix--;
      newSuffix--;
    }

    final insertedLen = newSuffix - prefix;
    return TextStyleRun.normalize(
      _spliceRuns(
        runs: oldRuns,
        replaceStart: prefix,
        replaceEnd: oldSuffix,
        insertedLen: insertedLen,
        insertedStyle: insertStyle,
      ),
      newText.length,
    );
  }

  static List<TextStyleRun> _spliceRuns({
    required List<TextStyleRun> runs,
    required int replaceStart,
    required int replaceEnd,
    required int insertedLen,
    required TextStyleRun insertedStyle,
  }) {
    final removedLen = replaceEnd - replaceStart;
    final delta = insertedLen - removedLen;
    final out = <TextStyleRun>[];

    for (final r in runs) {
      if (r.end <= replaceStart) {
        out.add(r);
      } else if (r.start >= replaceEnd) {
        out.add(r.copyWith(start: r.start + delta, end: r.end + delta));
      } else {
        // Overlapping run: keep left prefix and shifted right suffix.
        if (r.start < replaceStart) {
          out.add(r.copyWith(end: replaceStart));
        }
        if (r.end > replaceEnd) {
          out.add(r.copyWith(
            start: replaceStart + insertedLen,
            end: r.end + delta,
          ));
        }
      }
    }

    if (insertedLen > 0 && !insertedStyle.isEmptyStyle) {
      out.add(insertedStyle.copyWith(
        start: replaceStart,
        end: replaceStart + insertedLen,
      ));
    }

    return out;
  }
}
