import 'package:flame/components.dart';
import 'package:flutter/services.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/movement_limiter.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/config/key_binding_set.dart';

mixin Controllable on PositionComponent implements KeyboardHandler {
  final Set<ObjectState> currentStates = {};

  /// How fast the mover went in the last update, as a share of its speed
  /// across: 1 running sideways, less going up or down, 0 when it stood or
  /// pushed against something.
  double pace = 0;

  late final Map<ObjectState, Offset Function(Offset)> _stateToMoveFunctionMap;
  late final bool Function() _isBlocked;
  late final KeyBindingSet _keySet;
  late final int _xSpeed;
  late final int _ySpeed;

  PositionComponent get animation;

  /// Whether something else, the network for one, moves the component:
  /// [update] then only updates the children, and [pace] is theirs to set.
  bool get isExternallyDriven => false;

  void initControl(
      int xSpeed, int ySpeed, KeyBindingSet keySet, bool Function() isBlocked) {
    _xSpeed = xSpeed;
    _ySpeed = ySpeed;
    _keySet = keySet;
    _isBlocked = isBlocked;

    _stateToMoveFunctionMap = {
      ObjectState.up: (Offset offset) => Offset(offset.dx, offset.dy - _ySpeed),
      ObjectState.down: (Offset offset) =>
          Offset(offset.dx, offset.dy + _ySpeed),
      ObjectState.left: (Offset offset) =>
          Offset(offset.dx - _xSpeed, offset.dy),
      ObjectState.right: (Offset offset) =>
          Offset(offset.dx + _xSpeed, offset.dy),
    };
  }

  @override
  void update(double dt) {
    super.update(dt);

    if (isExternallyDriven) {
      return;
    }

    if (_isDeadOrBlocked() || dt <= 0) {
      pace = 0;
      return;
    }

    Offset offset = _calculateOffset();

    offset *= dt;

    _updateDirection(offset);

    offset = _applyMovementLimits(offset);

    _updatePosition(offset);

    pace = offset.distance / dt / _xSpeed;
  }

  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    if (_keySet.mapToState.containsKey(event.physicalKey)) {
      if (event is KeyUpEvent) {
        currentStates.remove(_keySet.mapToState[event.physicalKey]!);
      } else if (event is KeyDownEvent) {
        currentStates.add(_keySet.mapToState[event.physicalKey]!);
      }
    }
    return true;
  }

  void dead() {
    currentStates
      ..clear()
      ..add(ObjectState.dead);
  }

  bool isTurnLeft() => animation.anchor.x == Anchor.topRight.x;

  bool isTurnRight() => animation.anchor.x == Anchor.topLeft.x;

  void turnLeft() {
    if (!isTurnLeft()) {
      animation.flipHorizontallyAroundCenter();
      animation.anchor = Anchor.topRight;
      animation.position.x -= animation.size.x;
    }
  }

  void turnRight() {
    if (!isTurnRight()) {
      animation.flipHorizontallyAroundCenter();
      animation.anchor = Anchor.topLeft;
      animation.position.x -= animation.size.x;
    }
  }

  bool _isDeadOrBlocked() {
    return currentStates.contains(ObjectState.dead) ||
        currentStates.isEmpty ||
        _isBlocked();
  }

  Offset _calculateOffset() {
    Offset offset = Offset.zero;

    currentStates
        .where((state) => _stateToMoveFunctionMap.containsKey(state))
        .forEach((state) => offset = _stateToMoveFunctionMap[state]!(offset));

    return offset;
  }

  void _updateDirection(Offset offset) {
    if (offset.dx > 0) {
      turnRight();
    } else if (offset.dx < 0) {
      turnLeft();
    }
  }

  /// Checks the step against the arena border and every obstacle next to
  /// the mover, first across and then up or down with the across part
  /// taken, so it slides along what it pushes against.
  Offset _applyMovementLimits(Offset offset) {
    final arena = parent;
    if (arena == null) {
      return offset;
    }

    final limiters = [
      if (arena is MovementLimiter) arena as MovementLimiter,
      for (final child in arena.children.whereType<MovementLimiter>())
        if (child != this) child,
    ];

    var footprint = this.footprint;
    var dx = offset.dx;
    for (final limiter in limiters) {
      dx = limiter.limitMovement(footprint, Offset(dx, 0)).dx;
    }
    footprint = footprint.translate(dx, 0);

    var dy = offset.dy;
    for (final limiter in limiters) {
      dy = limiter.limitMovement(footprint, Offset(0, dy)).dy;
    }

    return Offset(dx, dy);
  }

  void _updatePosition(Offset offset) {
    if (offset != Offset.zero) {
      position
        ..x += offset.dx
        ..y += offset.dy;
    }
  }
}
