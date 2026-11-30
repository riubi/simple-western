import 'package:flutter/material.dart';
import 'package:simple_western/online/qr_scan.dart';

/// The camera preview the lobby's scan buttons open. One found code stops
/// the camera and goes to [onCode]; only built where [qrScanAvailable].
class QrScanner extends StatefulWidget {
  final void Function(String code) onCode;
  final void Function(String error) onError;

  const QrScanner({required this.onCode, required this.onError, super.key});

  @override
  State<QrScanner> createState() => _QrScannerState();
}

class _QrScannerState extends State<QrScanner> {
  @override
  void initState() {
    super.initState();
    registerQrScanView();
    // The platform view's video element is made during the first build, so
    // the scan starts right after it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Closed before the first frame: no camera for a scanner that is gone.
      if (mounted) {
        startQrScan(widget.onCode, widget.onError);
      }
    });
  }

  @override
  void dispose() {
    stopQrScan();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      const HtmlElementView(viewType: qrScanViewType);
}
