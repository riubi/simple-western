/// Scanning needs a browser's camera; everywhere else the lobby doesn't
/// offer it, so these never run there.
bool qrScanAvailable() => false;

void registerQrScanView() {}

void startQrScan(
    void Function(String code) onCode, void Function(String error) onError) {}

void stopQrScan() {}
