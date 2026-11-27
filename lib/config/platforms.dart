import 'package:flutter/foundation.dart';

class Platforms {
  /// Whether the game runs on a phone or a tablet, including mobile browsers.
  static bool isTouchDevice() =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;
}
