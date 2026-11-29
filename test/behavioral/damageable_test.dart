import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/damageable.dart';

class _Target extends PositionComponent with Damageable {
  @override
  int get maxHp => 3;
}

void main() {
  test('starts with full health', () {
    final target = _Target();

    expect(target.hp, 3);
    expect(target.eliminated, isFalse);
  });

  test('reports damage and is eliminated once at zero health', () {
    final target = _Target();
    final reportedHp = <int>[];
    var eliminations = 0;
    target
      ..addDamageListener(reportedHp.add)
      ..addEliminationListener(() => eliminations++);

    target
      ..damage(1)
      ..damage(2)
      ..damage(1);

    expect(reportedHp, [2, 0]);
    expect(target.eliminated, isTrue);
    expect(eliminations, 1);
  });

  test('removed listeners are not called', () {
    final target = _Target();
    var calls = 0;
    void listener(int hp) => calls++;

    target
      ..addDamageListener(listener)
      ..removeDamageListener(listener)
      ..damage(1);

    expect(calls, 0);
  });

  test('syncs hit points from the owner, down to elimination', () {
    final target = _Target();
    final reportedHp = <int>[];
    var eliminations = 0;
    target
      ..addDamageListener(reportedHp.add)
      ..addEliminationListener(() => eliminations++);

    target
      ..syncHp(2)
      ..syncHp(9)
      ..syncHp(0);

    expect(reportedHp, [2, 3, 0]);
    expect(target.hp, 0);
    expect(target.eliminated, isTrue);
    expect(eliminations, 1);

    target.syncHp(3);
    expect(target.hp, 0);
  });

  test('heals up to full health and reports it, but not the eliminated', () {
    final target = _Target();
    final healedTo = <int>[];
    target
      ..addHealListener(healedTo.add)
      ..damage(2)
      ..heal(1)
      ..heal(5)
      ..heal(1);

    expect(healedTo, [2, 3]);
    expect(target.hp, 3);

    target
      ..damage(3)
      ..heal(2);

    expect(target.eliminated, isTrue);
    expect(target.hp, 0);
    expect(healedTo, [2, 3]);
  });
}
