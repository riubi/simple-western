import 'package:flutter/services.dart';
import 'package:simple_western/behavioral/object_state.dart';

class KeyBindingSet {
  final Map<PhysicalKeyboardKey, ObjectState> mapToState;

  KeyBindingSet(this.mapToState);

  /// Menu names of the sets people on one keyboard play with, in hand-out
  /// order.
  static const localLabels = ['WASD', 'ARROWS'];

  static KeyBindingSet forLocal(int ordinal) => [wasd(), arrows()][ordinal - 1];

  static KeyBindingSet none() {
    return KeyBindingSet({});
  }

  static KeyBindingSet wasd() {
    return KeyBindingSet({
      PhysicalKeyboardKey.keyW: ObjectState.up,
      PhysicalKeyboardKey.keyS: ObjectState.down,
      PhysicalKeyboardKey.keyA: ObjectState.left,
      PhysicalKeyboardKey.keyD: ObjectState.right,
      PhysicalKeyboardKey.keyR: ObjectState.reload,
      PhysicalKeyboardKey.space: ObjectState.shoot,
      PhysicalKeyboardKey.keyE: ObjectState.dynamite,
    });
  }

  static KeyBindingSet arrows() {
    return KeyBindingSet({
      PhysicalKeyboardKey.arrowUp: ObjectState.up,
      PhysicalKeyboardKey.arrowDown: ObjectState.down,
      PhysicalKeyboardKey.arrowLeft: ObjectState.left,
      PhysicalKeyboardKey.arrowRight: ObjectState.right,
      PhysicalKeyboardKey.enter: ObjectState.reload,
      PhysicalKeyboardKey.shiftRight: ObjectState.shoot,
      PhysicalKeyboardKey.slash: ObjectState.dynamite,
    });
  }
}
