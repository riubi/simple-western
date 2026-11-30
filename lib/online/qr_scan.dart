import 'qr_scan_stub.dart' if (dart.library.js_util) 'qr_scan_web.dart' as impl;

/// The camera QR scanner the lobby's scan buttons open. Web only, like the
/// rest of online play; elsewhere [qrScanAvailable] is false and the lobby
/// never offers it.
const qrScanViewType = 'sw-qr-scan';

/// Whether this browser can open a camera for scanning.
bool qrScanAvailable() => impl.qrScanAvailable();

/// Registers the platform view the QrScanner widget shows. Once, before
/// it builds.
void registerQrScanView() => impl.registerQrScanView();

/// Starts the camera; one found code stops it and goes to [onCode], an
/// error opening the camera goes to [onError].
void startQrScan(void Function(String code) onCode,
        void Function(String error) onError) =>
    impl.startQrScan(onCode, onError);

void stopQrScan() => impl.stopQrScan();
