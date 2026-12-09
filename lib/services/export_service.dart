import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../models/rich_document.dart';

class ExportService {
  ExportService._();
  static const _uuid = Uuid();

  /// Builds a crisp multi-page PDF by laying out the document with Flutter's
  /// native HarfBuzz/Skia Nastaliq shaper and paginating strictly on line bounds.
  static Future<Uint8List> buildPdfBytes(UrduDocument doc) async {
    // A4 logical canvas dimensions (72 dpi points scaled 1:1, rasterized at 2.25x)
    const double pageWidth = 595.0;
    const double pageHeight = 842.0;
    const double marginX = 42.0;
    const double headerHeight = 52.0;
    const double footerHeight = 36.0;
    const double contentWidth = pageWidth - marginX * 2;
    const double contentHeight = pageHeight - headerHeight - footerHeight;
    const double pixelScale = 2.25;

    final paperBg = doc.paperTheme.background;
    final paperFg = doc.paperTheme.foreground;

    final baseStyle = TextStyle(
      fontFamily: doc.defaultFontFamily,
      fontSize: doc.defaultFontSize,
      color: paperFg,
      height: doc.lineHeight,
    );

    final span = _buildStyledSpan(doc, baseStyle);
    final painter = TextPainter(
      text: span,
      textDirection: doc.isRtl ? TextDirection.rtl : TextDirection.ltr,
      textAlign: doc.textAlign.flutterAlign,
    )..layout(maxWidth: contentWidth);

    final lineMetrics = painter.computeLineMetrics();
    final pageSlices = <_PageSlice>[];

    if (lineMetrics.isEmpty) {
      pageSlices.add(const _PageSlice(topY: 0, bottomY: contentHeight));
    } else {
      double currentTop = 0;
      double currentBottom = 0;
      for (final line in lineMetrics) {
        final lineTop = line.baseline - line.ascent;
        final lineBottom = line.baseline + line.descent;
        if (currentBottom > currentTop && (lineBottom - currentTop) > contentHeight) {
          pageSlices.add(_PageSlice(topY: currentTop, bottomY: currentBottom));
          currentTop = lineTop;
        }
        currentBottom = lineBottom;
      }
      pageSlices.add(_PageSlice(topY: currentTop, bottomY: currentBottom));
    }

    final pdf = pw.Document(title: doc.title, author: 'UrduPage');
    final totalPages = pageSlices.length;

    for (var i = 0; i < totalPages; i++) {
      final slice = pageSlices[i];
      final pngBytes = await _renderPagePng(
        painter: painter,
        docTitle: doc.title,
        pageNumber: i + 1,
        totalPages: totalPages,
        slice: slice,
        pageWidth: pageWidth,
        pageHeight: pageHeight,
        marginX: marginX,
        headerHeight: headerHeight,
        paperBg: paperBg,
        paperFg: paperFg,
        scale: pixelScale,
        isRtl: doc.isRtl,
      );

      final image = pw.MemoryImage(pngBytes);
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(image, fit: pw.BoxFit.contain),
        ),
      );
    }

    return pdf.save();
  }

  static Future<Uint8List> _renderPagePng({
    required TextPainter painter,
    required String docTitle,
    required int pageNumber,
    required int totalPages,
    required _PageSlice slice,
    required double pageWidth,
    required double pageHeight,
    required double marginX,
    required double headerHeight,
    required Color paperBg,
    required Color paperFg,
    required double scale,
    required bool isRtl,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scale, scale);

    // Paper background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, pageWidth, pageHeight),
      Paint()..color = paperBg,
    );

    // Header title + rule
    final headerPainter = TextPainter(
      text: TextSpan(
        text: docTitle,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: paperFg.withValues(alpha: 0.72),
        ),
      ),
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      maxLines: 1,
      ellipsis: '...',
    )..layout(maxWidth: pageWidth - marginX * 2);

    final titleX = isRtl ? pageWidth - marginX - headerPainter.width : marginX;
    headerPainter.paint(canvas, Offset(titleX, 18));

    canvas.drawLine(
      Offset(marginX, headerHeight - 8),
      Offset(pageWidth - marginX, headerHeight - 8),
      Paint()
        ..color = const Color(0xFF0D5C46).withValues(alpha: 0.30)
        ..strokeWidth = 0.8,
    );

    // Body text clipped cleanly to the current page's line slice
    final sliceHeight = (slice.bottomY - slice.topY).clamp(1.0, pageHeight - headerHeight - 36);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(marginX, headerHeight, pageWidth - marginX * 2, sliceHeight));
    painter.paint(canvas, Offset(marginX, headerHeight - slice.topY));
    canvas.restore();

    // Footer page number
    final footerPainter = TextPainter(
      text: TextSpan(
        text: 'UrduPage  •  $pageNumber / $totalPages',
        style: TextStyle(
          fontSize: 9.5,
          color: paperFg.withValues(alpha: 0.55),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: pageWidth - marginX * 2);
    footerPainter.paint(
      canvas,
      Offset((pageWidth - footerPainter.width) / 2, pageHeight - 24),
    );

    final picture = recorder.endRecording();
    final img = await picture.toImage(
      (pageWidth * scale).round(),
      (pageHeight * scale).round(),
    );
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return byteData!.buffer.asUint8List();
  }

  static TextSpan _buildStyledSpan(UrduDocument doc, TextStyle baseStyle) {
    final text = doc.plainText;
    final runs = doc.runs;
    if (text.isEmpty || runs.isEmpty) {
      return TextSpan(style: baseStyle, text: text);
    }
    final children = <InlineSpan>[];
    var cursor = 0;
    for (final run in runs) {
      final s = run.start.clamp(0, text.length);
      final e = run.end.clamp(0, text.length);
      if (s > cursor) {
        children.add(TextSpan(text: text.substring(cursor, s)));
      }
      if (e > s) {
        children.add(TextSpan(
          text: text.substring(s, e),
          style: run.toTextStyle(baseStyle),
        ));
      }
      if (e > cursor) cursor = e;
    }
    if (cursor < text.length) {
      children.add(TextSpan(text: text.substring(cursor)));
    }
    return TextSpan(style: baseStyle, children: children);
  }

  static String safeFileName(String title) {
    final cleaned = title.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_').trim();
    return cleaned.isEmpty ? 'urdupage_document' : cleaned;
  }

  static Future<void> shareAsTxt(UrduDocument doc) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${safeFileName(doc.title)}.txt'));
    await file.writeAsString(doc.plainText, encoding: utf8);
    await Share.shareXFiles([XFile(file.path)], subject: doc.title);
  }

  static Future<void> shareAsHtml(UrduDocument doc) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${safeFileName(doc.title)}.html'));
    await file.writeAsString(doc.toHtml(), encoding: utf8);
    await Share.shareXFiles([XFile(file.path)], subject: doc.title);
  }

  static Future<void> shareAsPdf(UrduDocument doc) async {
    final bytes = await buildPdfBytes(doc);
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${safeFileName(doc.title)}.pdf'));
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles([XFile(file.path)], subject: doc.title);
  }

  static Future<UrduDocument?> pickAndImportDocument() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'html', 'htm', 'json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;

    final picked = result.files.first;
    final rawBytes = picked.bytes ??
        (picked.path != null ? await File(picked.path!).readAsBytes() : null);
    if (rawBytes == null) return null;

    final content = utf8.decode(rawBytes, allowMalformed: true);
    final baseName = p.basenameWithoutExtension(picked.name);
    final ext = p.extension(picked.name).toLowerCase();
    final id = _uuid.v4();

    if (ext == '.json') {
      try {
        final decoded = jsonDecode(content);
        if (decoded is Map<String, dynamic> && decoded.containsKey('plainText')) {
          return UrduDocument.fromPortableJson(id: id, json: decoded);
        }
      } catch (_) {}
    }

    if (ext == '.html' || ext == '.htm') {
      return UrduDocument.fromHtml(id: id, title: baseName, html: content);
    }

    final now = DateTime.now();
    return UrduDocument(
      id: id,
      title: baseName.isEmpty ? 'Imported Note' : baseName,
      plainText: content,
      runsJson: '[]',
      createdAt: now,
      updatedAt: now,
    );
  }
}

class _PageSlice {
  const _PageSlice({required this.topY, required this.bottomY});
  final double topY;
  final double bottomY;
}
