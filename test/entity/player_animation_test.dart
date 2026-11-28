import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/entity/player_animation.dart';

PlayerAction _action(Set<ObjectState> states,
        {bool isBusy = false, bool isMoving = true}) =>
    PlayerAnimation.actionFor(states, isBusy: isBusy, isMoving: isMoving);

void main() {
  test('death wins over everything else', () {
    expect(
      _action({ObjectState.dead, ObjectState.reload, ObjectState.shoot}),
      PlayerAction.dying,
    );
  });

  test('reloading wins over shooting', () {
    expect(_action({ObjectState.reload, ObjectState.shoot}),
        PlayerAction.reloading);
  });

  test('shooting wins over walking', () {
    expect(
        _action({ObjectState.shoot, ObjectState.left}), PlayerAction.shooting);
  });

  test('walks while a movement key is held', () {
    expect(_action({ObjectState.up, ObjectState.right}), PlayerAction.walking);
  });

  test('stands instead of running on the spot against a wall', () {
    expect(
        _action({ObjectState.right}, isMoving: false), PlayerAction.standing);
  });

  test('stands when idle or busy finishing an action', () {
    expect(_action({}), PlayerAction.standing);
    expect(_action({ObjectState.left}, isBusy: true), PlayerAction.standing);
  });
}
