import 'dart:ui';

import 'package:flame/components.dart';

/// Something bullets fly through but break on the way: glass, as a lamp's,
/// a bottle's or a mirror's. A blast near it breaks it too.
mixin Pierceable on Component {
  /// Where bullets touch it, in its parent's coordinates, or null when
  /// nothing is left there to touch.
  Rect? get pierceZone;

  /// Broken by a bullet flying, or a blast pushing, in [direction]: 1
  /// right, -1 left.
  void pierce(double direction);
}
