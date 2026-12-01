import 'package:flame/components.dart';

/// An animal that a loud bang anywhere about frightens off.
mixin Skittish on Component {
  /// Frightens the animal off, away from [from].
  void startle(Vector2 from);
}
