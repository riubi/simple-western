import 'dart:js_interop';
import 'dart:ui_web';

import 'qr_scan.dart' show qrScanViewType;

@JS('swQrAvailable')
external bool _qrAvailable();

@JS('swQrCreateVideo')
external JSAny _createVideo();

@JS('swQrStart')
external void _qrStart(JSFunction onCode, JSFunction onError);

@JS('swQrStop')
external void _qrStop();

bool _registered = false;

/// Talks to web/qr.js, which owns the camera and the decoding.
bool qrScanAvailable() => _qrAvailable();

void registerQrScanView() {
  if (_registered) {
    return;
  }
  _registered = true;
  platformViewRegistry.registerViewFactory(
      qrScanViewType, (int viewId) => _createVideo());
}

void startQrScan(void Function(String code) onCode,
        void Function(String error) onError) =>
    _qrStart(
      ((JSString code) => onCode(code.toDart)).toJS,
      ((JSString error) => onError(error.toDart)).toJS,
    );

void stopQrScan() => _qrStop();
