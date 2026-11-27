import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/interface/touch_controls.dart';

void main() {
  test('an idle stick holds no movement', () {
    expect(TouchControls.movementStatesFor(JoystickDirection.idle), isEmpty);
  });

  test('straight directions hold one state', () {
    expect(TouchControls.movementStatesFor(JoystickDirection.up),
        {ObjectState.up});
    expect(TouchControls.movementStatesFor(JoystickDirection.right),
        {ObjectState.right});
    expect(TouchControls.movementStatesFor(JoystickDirection.down),
        {ObjectState.down});
    expect(TouchControls.movementStatesFor(JoystickDirection.left),
        {ObjectState.left});
  });

  test('diagonals hold both states', () {
    expect(TouchControls.movementStatesFor(JoystickDirection.upLeft),
        {ObjectState.up, ObjectState.left});
    expect(TouchControls.movementStatesFor(JoystickDirection.upRight),
        {ObjectState.up, ObjectState.right});
    expect(TouchControls.movementStatesFor(JoystickDirection.downLeft),
        {ObjectState.down, ObjectState.left});
    expect(TouchControls.movementStatesFor(JoystickDirection.downRight),
        {ObjectState.down, ObjectState.right});
  });

  test('never holds actions such as shooting', () {
    for (final direction in JoystickDirection.values) {
      expect(
        TouchControls.movementStatesFor(direction),
        isNot(contains(
            anyOf(ObjectState.shoot, ObjectState.reload, ObjectState.dead))),
      );
    }
  });
}
