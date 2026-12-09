import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import 'keyboard_layouts.dart';

/// Docked multi-layout Urdu/Arabic/English keyboard with quick diacritics strip
/// and long-press Backspace repeat.
class UrduKeyboardWidget extends StatefulWidget {
  const UrduKeyboardWidget({
    super.key,
    required this.layout,
    required this.onLayoutChanged,
    required this.onInsertText,
    required this.onBackspace,
    required this.onSwitchToSystemKeyboard,
    required this.onHideKeyboard,
  });

  final KeyboardLayoutKind layout;
  final ValueChanged<KeyboardLayoutKind> onLayoutChanged;
  final ValueChanged<String> onInsertText;
  final VoidCallback onBackspace;
  final VoidCallback onSwitchToSystemKeyboard;
  final VoidCallback onHideKeyboard;

  @override
  State<UrduKeyboardWidget> createState() => _UrduKeyboardWidgetState();
}

class _UrduKeyboardWidgetState extends State<UrduKeyboardWidget> {
  KeyboardLayer _layer = KeyboardLayer.normal;
  Timer? _backspaceTimer;

  @override
  void didUpdateWidget(covariant UrduKeyboardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layout != widget.layout) {
      _layer = KeyboardLayer.normal;
    }
  }

  @override
  void dispose() {
    _backspaceTimer?.cancel();
    super.dispose();
  }

  void _startBackspaceRepeat() {
    _backspaceTimer?.cancel();
    widget.onBackspace();
    _backspaceTimer = Timer.periodic(const Duration(milliseconds: 65), (_) {
      widget.onBackspace();
    });
  }

  void _stopBackspaceRepeat() {
    _backspaceTimer?.cancel();
    _backspaceTimer = null;
  }

  void _handleKey(KeySpec key) {
    HapticFeedback.selectionClick();
    switch (key.action) {
      case KeyAction.insert:
        widget.onInsertText(key.output);
        if (_layer == KeyboardLayer.shift && widget.layout != KeyboardLayoutKind.english) {
          setState(() => _layer = KeyboardLayer.normal);
        }
      case KeyAction.space:
        widget.onInsertText(' ');
      case KeyAction.enter:
        widget.onInsertText('\n');
      case KeyAction.backspace:
        widget.onBackspace();
      case KeyAction.shift:
        setState(() {
          _layer = _layer == KeyboardLayer.shift
              ? KeyboardLayer.normal
              : KeyboardLayer.shift;
        });
      case KeyAction.symbols:
        setState(() {
          _layer = _layer == KeyboardLayer.symbols
              ? KeyboardLayer.normal
              : KeyboardLayer.symbols;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF141B19) : const Color(0xFFE7E5DD);
    final keyBg = isDark ? const Color(0xFF232E2B) : Colors.white;
    final actionBg = isDark ? const Color(0xFF1B2421) : const Color(0xFFD5D2C8);
    final keyFg = isDark ? Colors.white : const Color(0xFF1B1F1D);

    final rows = KeyboardLayouts.rowsFor(widget.layout, _layer);

    return Material(
      color: bg,
      elevation: 6,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top bar: layout pills + system keyboard / hide buttons
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF101614) : const Color(0xFFDEDBD2),
                border: Border(
                  top: BorderSide(color: Colors.black.withValues(alpha: 0.12)),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: KeyboardLayoutKind.values.map((kind) {
                          final selected = kind == widget.layout;
                          return Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: ChoiceChip(
                              label: Text(
                                kind.nativeLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                                  color: selected ? Colors.white : keyFg,
                                ),
                              ),
                              selected: selected,
                              selectedColor: AppPalette.emerald,
                              backgroundColor: keyBg,
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              onSelected: (_) => widget.onLayoutChanged(kind),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Use Android System Keyboard',
                    icon: const Icon(Icons.keyboard_alt_outlined, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.onSwitchToSystemKeyboard,
                  ),
                  IconButton(
                    tooltip: 'Hide Keyboard',
                    icon: const Icon(Icons.keyboard_hide_outlined, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.onHideKeyboard,
                  ),
                ],
              ),
            ),

            // Quick diacritics / Urdu punctuation strip
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                itemCount: KeyboardLayouts.quickDiacritics.length,
                separatorBuilder: (_, __) => const SizedBox(width: 4),
                itemBuilder: (_, idx) {
                  final spec = KeyboardLayouts.quickDiacritics[idx];
                  return InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _handleKey(spec),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: keyBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
                      ),
                      child: Text(
                        spec.label,
                        style: TextStyle(
                          fontSize: 16,
                          fontFamily: AppFonts.amiri,
                          color: keyFg,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Keyboard rows
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: rows.map((row) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2.5),
                    child: Row(
                      children: row.map((spec) {
                        final isAction = spec.action != KeyAction.insert;
                        final isActiveShift =
                            spec.action == KeyAction.shift && _layer == KeyboardLayer.shift;
                        final isEnter = spec.action == KeyAction.enter;

                        final tileColor = isEnter
                            ? AppPalette.emerald
                            : isActiveShift
                                ? AppPalette.gold
                                : (isAction ? actionBg : keyBg);
                        final tileFg = isEnter ? Colors.white : keyFg;

                        Widget keyChild = Container(
                          height: 43,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: tileColor,
                            borderRadius: BorderRadius.circular(7),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.14),
                                offset: const Offset(0, 1),
                                blurRadius: 0.5,
                              ),
                            ],
                          ),
                          child: Text(
                            spec.label,
                            maxLines: 1,
                            overflow: TextOverflow.visible,
                            style: TextStyle(
                              fontSize: spec.action == KeyAction.space
                                  ? 13
                                  : (isAction ? 15 : 18),
                              fontWeight: isAction ? FontWeight.w600 : FontWeight.w500,
                              fontFamily: widget.layout == KeyboardLayoutKind.english || isAction
                                  ? null
                                  : AppFonts.amiri,
                              color: tileFg,
                            ),
                          ),
                        );

                        if (spec.action == KeyAction.backspace) {
                          keyChild = GestureDetector(
                            onTapDown: (_) => _startBackspaceRepeat(),
                            onTapUp: (_) => _stopBackspaceRepeat(),
                            onTapCancel: _stopBackspaceRepeat,
                            child: keyChild,
                          );
                        } else {
                          keyChild = GestureDetector(
                            onTap: () => _handleKey(spec),
                            child: keyChild,
                          );
                        }

                        return Expanded(
                          flex: (spec.flex * 10).round(),
                          child: keyChild,
                        );
                      }).toList(),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
