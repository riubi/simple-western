import 'package:flutter/foundation.dart';

import 'platforms_touch_stub.dart'
    if (dart.library.js_util) 'platforms_touch_web.dart' as impl;

class Platforms {
  /// Whether the game runs on a phone or a tablet, including mobile browsers.
  /// The platform check reads the browser's user agent; the coarse-pointer
  /// check on top of it catches the ones that report oddly.
  static bool isTouchDevice() =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android ||
      impl.hasCoarsePointer();
}
