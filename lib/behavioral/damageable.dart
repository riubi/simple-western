import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart';

/// Gives a component hit points and tells listeners about damage, healing
/// and elimination.
mixin Damageable on PositionComponent {
  final List<void Function(int hp)> _damageListeners = [];
  final List<void Function(int hp)> _healListeners = [];
  final List<void Function()> _eliminationListeners = [];

  bool _eliminated = false;

  int get maxHp;

  late int hp = maxHp;

  bool get eliminated => _eliminated;

  void damage(int strength) {
    if (_eliminated) {
      return;
    }

    hp -= strength;
    for (final listener in List.of(_damageListeners)) {
      listener(hp);
    }

    if (hp <= 0) {
      _eliminated = true;
      onEliminating();
    }
  }

  /// Takes hit points reported by the component's owner, as the other end
  /// of an online duel reports its own player, telling the listeners as
  /// damage would.
  void syncHp(int value) {
    if (_eliminated) {
      return;
    }

    hp = value.clamp(0, maxHp);
    for (final listener in List.of(_damageListeners)) {
      listener(hp);
    }

    if (hp <= 0) {
      _eliminated = true;
      onEliminating();
    }
  }

  /// Gives back up to [amount] hit points, never more than [maxHp]. The
  /// eliminated stay down.
  void heal(int amount) {
    if (_eliminated || hp >= maxHp) {
      return;
    }

    hp = min(maxHp, hp + amount);
    for (final listener in List.of(_healListeners)) {
      listener(hp);
    }
  }

  @mustCallSuper
  void onEliminating() {
    for (final listener in List.of(_eliminationListeners)) {
      listener();
    }
  }

  void addDamageListener(void Function(int hp) listener) =>
      _damageListeners.add(listener);

  void removeDamageListener(void Function(int hp) listener) =>
      _damageListeners.remove(listener);

  void addHealListener(void Function(int hp) listener) =>
      _healListeners.add(listener);

  void removeHealListener(void Function(int hp) listener) =>
      _healListeners.remove(listener);

  void addEliminationListener(void Function() listener) =>
      _eliminationListeners.add(listener);

  void removeEliminationListener(void Function() listener) =>
      _eliminationListeners.remove(listener);
}
