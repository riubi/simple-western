import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/weapon.dart';
import 'package:simple_western/entity/gun.dart';

void main() {
  test('starts with a full clip', () {
    expect(Gun(Weapon.revolver).bullets, Weapon.revolver.clipSize);
  });

  test('spends bullets until the clip is empty', () {
    final gun = Gun(Weapon.revolver);

    for (var i = 0; i < Weapon.revolver.clipSize; i++) {
      expect(gun.shoot(), isTrue);
    }

    expect(gun.bullets, 0);
    expect(gun.shoot(), isFalse);
    expect(gun.bullets, 0);
  });

  test('reloads one bullet at a time up to the clip size', () {
    final gun = Gun(Weapon.revolver)
      ..shoot()
      ..shoot();

    expect(gun.reload(), isTrue);
    expect(gun.bullets, Weapon.revolver.clipSize - 1);
    expect(gun.reload(), isTrue);
    expect(gun.reload(), isFalse);
    expect(gun.bullets, Weapon.revolver.clipSize);
  });

  test('tells listeners about every change of the clip', () {
    final reported = <int>[];
    final gun = Gun(Weapon.revolver)..addClipListener(reported.add);

    gun
      ..shoot()
      ..reload()
      ..reload();

    expect(reported, [Weapon.revolver.clipSize - 1, Weapon.revolver.clipSize]);
  });

  test('refills the whole clip at once', () {
    final gun = Gun(Weapon.revolver)
      ..shoot()
      ..shoot()
      ..shoot();
    final reported = <int>[];
    gun
      ..addClipListener(reported.add)
      ..refill()
      ..refill();

    expect(gun.bullets, Weapon.revolver.clipSize);
    expect(reported, [Weapon.revolver.clipSize]);
  });

  test('is full until it fires, and again once loaded', () {
    final gun = Gun(Weapon.shotgun);
    expect(gun.isFull, isTrue);
    gun.shoot();
    expect(gun.isFull, isFalse);
    gun.reload();
    expect(gun.isFull, isTrue);
  });
}
