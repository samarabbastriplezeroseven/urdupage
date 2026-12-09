import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../models/rich_document.dart';
import '../services/export_service.dart';

class PdfPreviewScreen extends StatelessWidget {
  const PdfPreviewScreen({super.key, required this.document});

  final UrduDocument document;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('PDF Preview • ${document.title}'),
      ),
      body: PdfPreview(
        pdfFileName: '${ExportService.safeFileName(document.title)}.pdf',
        canChangeOrientation: false,
        canChangePageFormat: false,
        build: (_) => ExportService.buildPdfBytes(document),
      ),
    );
  }
}
