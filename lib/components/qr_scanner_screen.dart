import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pos_billing/helper/colors.dart';

/// Same scanner as the old POS billing app (mobile_scanner): reads one code, hands it to
/// [scannedCode] and closes.
class QRScannerScreen extends StatefulWidget {
  final Function(String) scannedCode;

  const QRScannerScreen({super.key, required this.scannedCode});

  /// Opens the scanner full screen (root navigator, so it covers any open bottom sheet) and
  /// returns the scanned code, or null if the cashier closes it.
  static Future<String?> scan(BuildContext context) async {
    String? result;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) => QRScannerScreen(scannedCode: (code) => result = code),
      ),
    );
    return result;
  }

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  final MobileScannerController controller = MobileScannerController(
    autoZoom: true,
  );

  bool _isScanned = false; // lock – only the first read counts

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          'Scan Barcode',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.iconOnPrimary,
      ),
      body: MobileScanner(
        controller: controller,
        onDetect: (capture) {
          if (_isScanned) return; // ignore duplicates
          if (capture.barcodes.isEmpty) return;

          final code = capture.barcodes.first.rawValue;
          if (code == null || code.trim().isEmpty) return;

          _isScanned = true; // lock
          controller.stop(); // stop camera

          widget.scannedCode(code.trim());
          Navigator.pop(context); // single pop
        },
      ),
    );
  }
}
