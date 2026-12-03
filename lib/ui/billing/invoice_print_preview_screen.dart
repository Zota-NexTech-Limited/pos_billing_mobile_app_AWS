import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_native_html_to_pdf/flutter_native_html_to_pdf.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:pos_billing/components/app_bars/app_header_bar.dart';
import 'package:pos_billing/components/common/app_state_view.dart';
import 'package:pos_billing/helper/app_log.dart';
import 'package:pos_billing/helper/colors.dart';

/// Tax invoice preview: the filled HTML template turned into a PDF with
/// flutter_native_html_to_pdf (printing's convertHtml never finished on Android),
/// then shown / printed / shared with the printing package.
///
/// The HTML is converted ONCE and the bytes are reused on every rebuild.
class InvoicePrintPreviewScreen extends StatefulWidget {
  final String html;
  final String documentName;

  const InvoicePrintPreviewScreen({
    super.key,
    required this.html,
    required this.documentName,
  });

  static const PdfPageFormat pageFormat = PdfPageFormat.a4;
  static const Duration convertTimeout = Duration(seconds: 30);

  /// HTML → PDF bytes, with a time limit so a stuck conversion can't hang the screen.
  static Future<Uint8List> convert(String html) =>
      _convert(html).timeout(convertTimeout);

  static Future<Uint8List> _convert(String html) async {
    final dir = await getTemporaryDirectory();
    final name = 'invoice_${DateTime.now().millisecondsSinceEpoch}';
    final File? file = await FlutterNativeHtmlToPdf().convertHtmlToPdf(
      html: html,
      targetDirectory: dir.path,
      targetName: name,
    );
    if (file == null || !await file.exists()) {
      throw StateError('HTML to PDF returned no file');
    }
    final bytes = await file.readAsBytes();
    try {
      await file.delete(); // temp copy – the bytes are kept in memory
    } catch (_) {}
    return bytes;
  }

  /// Straight to the system print dialog, no preview.
  static Future<bool> printDirect({
    required String html,
    required String documentName,
  }) async {
    final bytes = await convert(html);
    return Printing.layoutPdf(
      name: documentName,
      format: pageFormat,
      onLayout: (_) async => bytes,
    );
  }

  @override
  State<InvoicePrintPreviewScreen> createState() =>
      _InvoicePrintPreviewScreenState();
}

class _InvoicePrintPreviewScreenState extends State<InvoicePrintPreviewScreen> {
  Uint8List? pdf;
  String? error;

  @override
  void initState() {
    super.initState();
    convert();
  }

  Future<void> convert() async {
    setState(() {
      pdf = null;
      error = null;
    });
    try {
      final bytes = await InvoicePrintPreviewScreen.convert(widget.html);
      if (!mounted) return;
      if (bytes.isEmpty) throw StateError('Empty PDF');
      setState(() => pdf = bytes);
    } catch (e) {
      AppLog.d('Invoice PDF conversion failed: $e');
      if (!mounted) return;
      setState(
        () => error = e is TimeoutException
            ? 'Creating the PDF took too long.'
            : "Couldn't create the invoice PDF.",
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          AppHeaderBar(
            title: 'Print Invoice',
            subtitle: widget.documentName,
            onBack: () => Navigator.pop(context),
          ),
          Expanded(child: body()),
        ],
      ),
    );
  }

  Widget body() {
    if (error != null) {
      return AppStateView(
        icon: Icons.picture_as_pdf_outlined,
        title: error!,
        message: 'Please try again.',
        actionLabel: 'Retry',
        onAction: convert,
      );
    }
    final bytes = pdf;
    if (bytes == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    return PdfPreview(
      initialPageFormat: InvoicePrintPreviewScreen.pageFormat,
      canChangePageFormat: false,
      canChangeOrientation: false,
      canDebug: false,
      allowPrinting: true,
      allowSharing: true,
      pdfFileName: '${_fileName(widget.documentName)}.pdf',
      loadingWidget: const CircularProgressIndicator(color: AppColors.primary),
      // already converted – every rebuild just reuses the same bytes
      build: (_) async => bytes,
    );
  }

  /// "INV/24/001" → "INV-24-001" (safe as a file name).
  static String _fileName(String s) {
    final clean = s.replaceAll(RegExp(r'[^A-Za-z0-9 ._-]'), '-').trim();
    return clean.isEmpty ? 'Invoice' : clean;
  }
}
