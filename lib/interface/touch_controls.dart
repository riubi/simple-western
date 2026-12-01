import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/input.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/game_text_style.dart';

/// On-screen controls for phones and tablets: a joystick to move and buttons
/// to shoot, reload, throw dynamite and pause.
///
/// Like the keyboard and the bots, it only writes [ObjectState]s into the
/// player's `currentStates`, so the rest of the game doesn't know about it.
class TouchControls extends PositionComponent with HasGameReference {
  /// Width the arena leaves free on each side so the controls cover less of
  /// it.
  static const sideReserve = 96.0;

  static const _margin = 24.0;
  static const _stickRadius = 56.0;
  static const _knobRadius = 24.0;
  static const _fireRadius = 40.0;
  static const _reloadRadius = 28.0;
  static const _dynamiteRadius = 24.0;
  static const _pauseRadius = 20.0;
  static const _buttonGap = 14.0;

  /// Share of the stick's reach that is ignored, so a resting thumb doesn't
  /// walk the player.
  static const _deadZone = 0.04;

  static final _stickPaint = Paint()..color = const Color(0x40FFFFFF);
  static final _knobPaint = Paint()..color = const Color(0x99FFFFFF);

  final Player _player;
  final void Function() _onPause;
  final Set<ObjectState> _appliedMovement = {};

  late final JoystickComponent _joystick = JoystickComponent(
    knob: CircleComponent(radius: _knobRadius, paint: _knobPaint),
    background: CircleComponent(radius: _stickRadius, paint: _stickPaint),
    margin: const EdgeInsets.only(left: _margin, bottom: _margin),
  );

  TouchControls(this._player, {required void Function() onPause})
      : _onPause = onPause,
        super(priority: 1);

  /// Maps a joystick direction to the movement states it holds.
  static Set<ObjectState> movementStatesFor(JoystickDirection direction) =>
      switch (direction) {
        JoystickDirection.up => const {ObjectState.up},
        JoystickDirection.upRight => const {ObjectState.up, ObjectState.right},
        JoystickDirection.right => const {ObjectState.right},
        JoystickDirection.downRight => const {
            ObjectState.down,
            ObjectState.right
          },
        JoystickDirection.down => const {ObjectState.down},
        JoystickDirection.downLeft => const {
            ObjectState.down,
            ObjectState.left
          },
        JoystickDirection.left => const {ObjectState.left},
        JoystickDirection.upLeft => const {ObjectState.up, ObjectState.left},
        JoystickDirection.idle => const {},
      };

  @override
  void onGameResize(Vector2 size) {
    // Children position themselves by margins against this size.
    this.size.setFrom(size);
    super.onGameResize(size);
  }

  @override
  Future<void> onLoad() async {
    // The children read this size while loading, before the first resize.
    size.setFrom(game.size);

    await addAll([
      _joystick,
      TouchButton(
        'FIRE',
        radius: _fireRadius,
        margin: const EdgeInsets.only(right: _margin, bottom: _margin),
        onPress: () => _hold(ObjectState.shoot, isHeld: true),
        onRelease: () => _hold(ObjectState.shoot, isHeld: false),
      ),
      TouchButton(
        'RELOAD',
        radius: _reloadRadius,
        fontSize: 9,
        margin: const EdgeInsets.only(
          right: _margin + _fireRadius - _reloadRadius,
          bottom: _margin + _fireRadius * 2 + _buttonGap,
        ),
        onPress: () => _hold(ObjectState.reload, isHeld: true),
        onRelease: () => _hold(ObjectState.reload, isHeld: false),
      ),
      // Over reload, inside the room the arena leaves free.
      TouchButton(
        'TNT',
        radius: _dynamiteRadius,
        fontSize: 11,
        margin: const EdgeInsets.only(
          right: _margin + _fireRadius - _dynamiteRadius,
          bottom: _margin +
              _fireRadius * 2 +
              _buttonGap +
              _reloadRadius * 2 +
              _buttonGap,
        ),
        onPress: () => _hold(ObjectState.dynamite, isHeld: true),
        onRelease: () => _hold(ObjectState.dynamite, isHeld: false),
      ),
      TouchButton(
        'II',
        radius: _pauseRadius,
        margin: const EdgeInsets.only(right: _margin, top: _margin),
        onPress: _onPause,
      ),
    ]);

    await super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);

    final direction = _joystick.intensity < _deadZone
        ? JoystickDirection.idle
        : _joystick.direction;
    _applyMovement(movementStatesFor(direction));
  }

  /// Replaces only the movement this controller added before, so a keyboard
  /// on a tablet keeps working alongside it.
  void _applyMovement(Set<ObjectState> wanted) {
    if (_player.eliminated) {
      return;
    }

    _player.currentStates
      ..removeAll(_appliedMovement.difference(wanted))
      ..addAll(wanted);
    _appliedMovement
      ..clear()
      ..addAll(wanted);
  }

  void _hold(ObjectState state, {required bool isHeld}) {
    if (_player.eliminated) {
      return;
    }

    if (isHeld) {
      _player.currentStates.add(state);
    } else {
      _player.currentStates.remove(state);
    }
  }
}

/// A round on-screen button that reports presses and releases.
class TouchButton extends HudMarginComponent with TapCallbacks {
  static final _idlePaint = Paint()..color = const Color(0x55000000);
  static final _pressedPaint = Paint()..color = const Color(0x77FFFFFF);
  static final _borderPaint = Paint()
    ..color = const Color(0x99FFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  final String label;
  final void Function()? onPress;
  final void Function()? onRelease;
  final TextPaint _textPaint;
  bool _isPressed = false;

  TouchButton(
    this.label, {
    required double radius,
    required EdgeInsets margin,
    this.onPress,
    this.onRelease,
    double fontSize = 14,
  })  : _textPaint = TextPaint(
          style: GameTextStyle.build(
            fontSize: fontSize,
            letterSpacing: 1,
            height: 1,
          ),
        ),
        super(
          margin: margin,
          size: Vector2.all(radius * 2),
          anchor: Anchor.center,
        );

  bool get isPressed => _isPressed;

  @override
  void render(Canvas canvas) {
    final center = Offset(size.x / 2, size.y / 2);
    final radius = size.x / 2;

    canvas
      ..drawCircle(center, radius, _isPressed ? _pressedPaint : _idlePaint)
      ..drawCircle(center, radius - 1, _borderPaint);
    _textPaint.render(canvas, label, size / 2, anchor: Anchor.center);
  }

  @override
  void onTapDown(TapDownEvent event) {
    _isPressed = true;
    onPress?.call();
  }

  @override
  void onTapUp(TapUpEvent event) => _release();

  /// A tap is cancelled when the thumb slides too far, so treat it as a
  /// release and never leave the button stuck.
  @override
  void onTapCancel(TapCancelEvent event) => _release();

  void _release() {
    if (!_isPressed) {
      return;
    }

    _isPressed = false;
    onRelease?.call();
  }
}
