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

import '../inpage/inpage_codec.dart';
import '../inpage/ole2_codec.dart';
import '../models/rich_document.dart';

class ExportService {
  ExportService._();
  static const _uuid = Uuid();

  static PdfPageFormat _pdfFormatFor(UrduDocument doc) {
    const mmToPt = 72.0 / 25.4;
    final wMm = doc.isLandscape ? doc.pageSize.heightMm : doc.pageSize.widthMm;
    final hMm = doc.isLandscape ? doc.pageSize.widthMm : doc.pageSize.heightMm;
    return PdfPageFormat(wMm * mmToPt, hMm * mmToPt);
  }

  /// Builds a crisp multi-page PDF honoring PC Page Setup (A4/Legal/Letter/A5,
  /// landscape, custom margins including 4" Stamp Paper top margin, 1–2 columns,
  /// page borders, letter spacing) using Flutter's native Nastaliq shaper.
  static Future<Uint8List> buildPdfBytes(UrduDocument doc) async {
    const double mmToPt = 72.0 / 25.4;
    final double pageWidth =
        (doc.isLandscape ? doc.pageSize.heightMm : doc.pageSize.widthMm) * mmToPt;
    final double pageHeight =
        (doc.isLandscape ? doc.pageSize.widthMm : doc.pageSize.heightMm) * mmToPt;

    final double marginH = doc.marginHorizontalMm.clamp(6.0, 60.0) * mmToPt;
    final double marginTop = doc.marginTopMm.clamp(8.0, 160.0) * mmToPt;
    final double marginBottom = doc.marginBottomMm.clamp(8.0, 60.0) * mmToPt;
    const double headerReserve = 24.0;
    const double footerReserve = 24.0;
    final double effectiveTop = marginTop + headerReserve;
    final double effectiveBottom = marginBottom + footerReserve;

    final int cols = doc.columnCount.clamp(1, 2);
    const double colGap = 18.0;
    final double totalContentWidth = (pageWidth - marginH * 2).clamp(120.0, pageWidth);
    final double colWidth = cols == 2
        ? (totalContentWidth - colGap) / 2
        : totalContentWidth;
    final double contentHeight = (pageHeight - effectiveTop - effectiveBottom).clamp(120.0, pageHeight);
    const double pixelScale = 2.25;

    final paperBg = doc.paperTheme.background;
    final paperFg = doc.paperTheme.foreground;

    final baseStyle = TextStyle(
      fontFamily: doc.defaultFontFamily,
      fontSize: doc.defaultFontSize,
      color: paperFg,
      height: doc.lineHeight,
      letterSpacing: doc.letterSpacing == 0 ? null : doc.letterSpacing,
    );

    final span = _buildStyledSpan(doc, baseStyle);
    final painter = TextPainter(
      text: span,
      textDirection: doc.isRtl ? TextDirection.rtl : TextDirection.ltr,
      textAlign: doc.textAlign.flutterAlign,
    )..layout(maxWidth: colWidth);

    final lineMetrics = painter.computeLineMetrics();
    final columnSlices = <_PageSlice>[];

    if (lineMetrics.isEmpty) {
      columnSlices.add(const _PageSlice(topY: 0, bottomY: 1));
    } else {
      double currentTop = 0;
      double currentBottom = 0;
      for (final line in lineMetrics) {
        final lineTop = line.baseline - line.ascent;
        final lineBottom = line.baseline + line.descent;
        if (currentBottom > currentTop && (lineBottom - currentTop) > contentHeight) {
          columnSlices.add(_PageSlice(topY: currentTop, bottomY: currentBottom));
          currentTop = lineTop;
        }
        currentBottom = lineBottom;
      }
      columnSlices.add(_PageSlice(topY: currentTop, bottomY: currentBottom));
    }

    // Group column slices onto pages (1 slice/page or 2 slices/page for 2-column mode).
    final pages = <List<_PageSlice>>[];
    for (var i = 0; i < columnSlices.length; i += cols) {
      final end = (i + cols <= columnSlices.length) ? i + cols : columnSlices.length;
      pages.add(columnSlices.sublist(i, end));
    }

    final pdfFormat = _pdfFormatFor(doc);
    final pdf = pw.Document(title: doc.title, author: 'UrduPage');
    final totalPages = pages.length;

    for (var i = 0; i < totalPages; i++) {
      final pngBytes = await _renderPagePng(
        painter: painter,
        doc: doc,
        pageNumber: i + 1,
        totalPages: totalPages,
        slices: pages[i],
        pageWidth: pageWidth,
        pageHeight: pageHeight,
        marginH: marginH,
        marginTop: marginTop,
        effectiveTop: effectiveTop,
        colWidth: colWidth,
        colGap: colGap,
        contentHeight: contentHeight,
        paperBg: paperBg,
        paperFg: paperFg,
        scale: pixelScale,
      );

      final image = pw.MemoryImage(pngBytes);
      pdf.addPage(
        pw.Page(
          pageFormat: pdfFormat,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(image, fit: pw.BoxFit.contain),
        ),
      );
    }

    return pdf.save();
  }

  static Future<Uint8List> _renderPagePng({
    required TextPainter painter,
    required UrduDocument doc,
    required int pageNumber,
    required int totalPages,
    required List<_PageSlice> slices,
    required double pageWidth,
    required double pageHeight,
    required double marginH,
    required double marginTop,
    required double effectiveTop,
    required double colWidth,
    required double colGap,
    required double contentHeight,
    required Color paperBg,
    required Color paperFg,
    required double scale,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scale, scale);

    canvas.drawRect(
      Rect.fromLTWH(0, 0, pageWidth, pageHeight),
      Paint()..color = paperBg,
    );

    // Optional Page Border (InPage PC border presets)
    _drawPageBorder(canvas, doc.borderStyle, pageWidth, pageHeight);

    // Header title (skip drawing intrusive header bar on Stamp Paper top area if >= 60mm)
    if (doc.marginTopMm < 60) {
      final headerPainter = TextPainter(
        text: TextSpan(
          text: doc.title,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: paperFg.withValues(alpha: 0.68),
          ),
        ),
        textDirection: doc.isRtl ? TextDirection.rtl : TextDirection.ltr,
        maxLines: 1,
        ellipsis: '...',
      )..layout(maxWidth: pageWidth - marginH * 2);

      final titleX = doc.isRtl ? pageWidth - marginH - headerPainter.width : marginH;
      headerPainter.paint(canvas, Offset(titleX, (marginTop - 6).clamp(14.0, marginTop)));

      canvas.drawLine(
        Offset(marginH, effectiveTop - 8),
        Offset(pageWidth - marginH, effectiveTop - 8),
        Paint()
          ..color = const Color(0xFF0D5C46).withValues(alpha: 0.25)
          ..strokeWidth = 0.75,
      );
    }

    // Draw 1 or 2 columns (RTL places column 1 on the right side).
    final cols = doc.columnCount.clamp(1, 2);
    for (var c = 0; c < slices.length; c++) {
      final slice = slices[c];
      final colX = cols == 2 && doc.isRtl
          ? (c == 0 ? marginH + colWidth + colGap : marginH)
          : marginH + c * (colWidth + colGap);

      final sliceHeight = (slice.bottomY - slice.topY).clamp(1.0, contentHeight);
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(colX, effectiveTop, colWidth, sliceHeight));
      painter.paint(canvas, Offset(colX, effectiveTop - slice.topY));
      canvas.restore();
    }

    // Footer page number
    final footerPainter = TextPainter(
      text: TextSpan(
        text: 'UrduPage  •  $pageNumber / $totalPages',
        style: TextStyle(
          fontSize: 9,
          color: paperFg.withValues(alpha: 0.52),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: pageWidth - marginH * 2);
    footerPainter.paint(
      canvas,
      Offset((pageWidth - footerPainter.width) / 2, pageHeight - 22),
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

  static void _drawPageBorder(
    Canvas canvas,
    PageBorderStyle style,
    double pageWidth,
    double pageHeight,
  ) {
    if (style == PageBorderStyle.none) return;
    const inset = 18.0;
    final outer = Rect.fromLTWH(inset, inset, pageWidth - inset * 2, pageHeight - inset * 2);

    switch (style) {
      case PageBorderStyle.none:
        return;
      case PageBorderStyle.single:
        canvas.drawRect(
          outer,
          Paint()
            ..color = const Color(0xFF1A1D1B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      case PageBorderStyle.doubleLine:
        canvas.drawRect(
          outer,
          Paint()
            ..color = const Color(0xFF1A1D1B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
        canvas.drawRect(
          outer.deflate(4.0),
          Paint()
            ..color = const Color(0xFF1A1D1B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
      case PageBorderStyle.ornate:
        canvas.drawRect(
          outer,
          Paint()
            ..color = const Color(0xFF0D5C46)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
        canvas.drawRect(
          outer.deflate(4.5),
          Paint()
            ..color = const Color(0xFFC59B27)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );
        // Subtle corner squares
        final cornerPaint = Paint()..color = const Color(0xFFC59B27);
        for (final pt in [
          outer.topLeft,
          outer.topRight - const Offset(8, 0),
          outer.bottomLeft - const Offset(0, 8),
          outer.bottomRight - const Offset(8, 8),
        ]) {
          canvas.drawRect(Rect.fromLTWH(pt.dx, pt.dy, 8, 8), cornerPaint);
        }
    }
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

  static Future<void> shareAsInp(UrduDocument doc) async {
    final bytes = InPageCodec.encode(doc);
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${safeFileName(doc.title)}.inp'));
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles([XFile(file.path)], subject: '${doc.title}.inp');
  }

  static Future<void> shareAsInpAndB01(UrduDocument doc) async {
    final bytes = InPageCodec.encode(doc);
    final dir = await getTemporaryDirectory();
    final base = safeFileName(doc.title);
    final inpFile = File(p.join(dir.path, '$base.inp'));
    final b01File = File(p.join(dir.path, '$base.B01'));
    await inpFile.writeAsBytes(bytes, flush: true);
    await b01File.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles(
      [XFile(inpFile.path), XFile(b01File.path)],
      subject: '$base (.inp + .B01)',
    );
  }

  /// Automatically saves a local `.B01` InPage backup copy for the document.
  static Future<File> saveLocalB01Backup(UrduDocument doc) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(docsDir.path, 'b01_backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    final file = File(p.join(backupDir.path, '${doc.id}.B01'));
    final bytes = InPageCodec.encode(doc);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<UrduDocument?> loadLocalB01Backup(UrduDocument current) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final file = File(p.join(docsDir.path, 'b01_backups', '${current.id}.B01'));
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    final decoded = InPageCodec.decode(bytes, id: current.id, title: current.title);
    return current.copyWith(
      plainText: decoded.plainText,
      runsJson: decoded.runsJson,
      updatedAt: DateTime.now(),
    );
  }

  static Future<UrduDocument?> pickAndImportDocument() async {
    // Use FileType.any because Android's SAF file picker grays out `.inp` / `.B01`
    // under FileType.custom when MIME types are unregistered.
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;

    final picked = result.files.first;
    final rawBytes = picked.bytes ??
        (picked.path != null ? await File(picked.path!).readAsBytes() : null);
    if (rawBytes == null) return null;

    return importFromBytes(picked.name, rawBytes);
  }

  /// Auto-detects `.inp`, `.B01`, `.json`, `.html`, or `.txt` from filename + magic bytes.
  static UrduDocument importFromBytes(String fileName, Uint8List rawBytes) {
    final baseName = p.basenameWithoutExtension(fileName);
    final ext = p.extension(fileName).toLowerCase();
    final id = _uuid.v4();
    final title = baseName.isEmpty ? 'Imported Document' : baseName;

    if (ext == '.inp' || ext == '.b01' || Ole2Codec.isOle2(rawBytes)) {
      return InPageCodec.decode(rawBytes, id: id, title: title);
    }

    final content = utf8.decode(rawBytes, allowMalformed: true);
    if (ext == '.json') {
      try {
        final decoded = jsonDecode(content);
        if (decoded is Map<String, dynamic> && decoded.containsKey('plainText')) {
          return UrduDocument.fromPortableJson(id: id, json: decoded);
        }
      } catch (_) {}
    }

    if (ext == '.html' || ext == '.htm') {
      return UrduDocument.fromHtml(id: id, title: title, html: content);
    }

    final now = DateTime.now();
    return UrduDocument(
      id: id,
      title: title,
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
