import 'package:flutter/material.dart';
import '../models/rich_document.dart';
import '../theme/app_theme.dart';

/// InPage PC-style Page Setup sheet (Page size, Stamp Paper 4" top margin preset,
/// portrait/landscape, margins, 1–2 columns, and page borders).
class PageSetupSheet extends StatefulWidget {
  const PageSetupSheet({super.key, required this.document});

  final UrduDocument document;

  @override
  State<PageSetupSheet> createState() => _PageSetupSheetState();
}

class _PageSetupSheetState extends State<PageSetupSheet> {
  late PageSizePreset _pageSize;
  late bool _isLandscape;
  late double _marginTopMm;
  late double _marginBottomMm;
  late double _marginHorizontalMm;
  late int _columnCount;
  late PageBorderStyle _borderStyle;

  @override
  void initState() {
    super.initState();
    _pageSize = widget.document.pageSize;
    _isLandscape = widget.document.isLandscape;
    _marginTopMm = widget.document.marginTopMm;
    _marginBottomMm = widget.document.marginBottomMm;
    _marginHorizontalMm = widget.document.marginHorizontalMm;
    _columnCount = widget.document.columnCount;
    _borderStyle = widget.document.borderStyle;
  }

  void _applyStampPaperPreset() {
    setState(() {
      _pageSize = PageSizePreset.legal;
      _isLandscape = false;
      _marginTopMm = 102.0; // 4 inches top space for Stamp Paper header
      _marginBottomMm = 18.0;
      _marginHorizontalMm = 18.0;
    });
  }

  void _applyStandardPreset() {
    setState(() {
      _pageSize = PageSizePreset.a4;
      _isLandscape = false;
      _marginTopMm = 18.0;
      _marginBottomMm = 16.0;
      _marginHorizontalMm = 15.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.auto_stories_outlined, color: AppPalette.emerald),
                SizedBox(width: 8),
                Text(
                  'Page Setup • صفحہ کی ترتیب',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.gavel, size: 17),
                  label: const Text('Stamp Paper (Legal + 4″ Top)'),
                  onPressed: _applyStampPaperPreset,
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.article_outlined, size: 17),
                  label: const Text('Standard A4'),
                  onPressed: _applyStandardPreset,
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<PageSizePreset>(
              value: _pageSize,
              decoration: const InputDecoration(
                labelText: 'Page Size',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: PageSizePreset.values
                  .map((p) => DropdownMenuItem(value: p, child: Text(p.label)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _pageSize = v);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Portrait')),
                      ButtonSegment(value: true, label: Text('Landscape')),
                    ],
                    selected: {_isLandscape},
                    onSelectionChanged: (s) => setState(() => _isLandscape = s.first),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 1, label: Text('1 Col')),
                      ButtonSegment(value: 2, label: Text('2 Cols')),
                    ],
                    selected: {_columnCount},
                    onSelectionChanged: (s) => setState(() => _columnCount = s.first),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<PageBorderStyle>(
              value: _borderStyle,
              decoration: const InputDecoration(
                labelText: 'Page Border (Print / PDF)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: PageBorderStyle.values
                  .map((b) => DropdownMenuItem(value: b, child: Text(b.label)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _borderStyle = v);
              },
            ),
            const SizedBox(height: 14),
            Text('Top Margin: ${_marginTopMm.round()} mm (${(_marginTopMm / 25.4).toStringAsFixed(1)} in)'),
            Slider(
              value: _marginTopMm.clamp(8.0, 140.0),
              min: 8,
              max: 140,
              divisions: 66,
              onChanged: (v) => setState(() => _marginTopMm = v),
            ),
            Text('Side Margins (Left/Right): ${_marginHorizontalMm.round()} mm'),
            Slider(
              value: _marginHorizontalMm.clamp(6.0, 45.0),
              min: 6,
              max: 45,
              divisions: 39,
              onChanged: (v) => setState(() => _marginHorizontalMm = v),
            ),
            Text('Bottom Margin: ${_marginBottomMm.round()} mm'),
            Slider(
              value: _marginBottomMm.clamp(8.0, 45.0),
              min: 8,
              max: 45,
              divisions: 37,
              onChanged: (v) => setState(() => _marginBottomMm = v),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              icon: const Icon(Icons.check),
              label: const Text('Apply Page Setup'),
              onPressed: () {
                Navigator.of(context).pop(
                  widget.document.copyWith(
                    pageSize: _pageSize,
                    isLandscape: _isLandscape,
                    marginTopMm: _marginTopMm,
                    marginBottomMm: _marginBottomMm,
                    marginHorizontalMm: _marginHorizontalMm,
                    columnCount: _columnCount,
                    borderStyle: _borderStyle,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
