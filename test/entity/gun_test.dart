import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/entity/gun.dart';

void main() {
  test('starts with a full clip', () {
    expect(Gun().bullets, Gun.clipSize);
  });

  test('spends bullets until the clip is empty', () {
    final gun = Gun();

    for (var i = 0; i < Gun.clipSize; i++) {
      expect(gun.shoot(), isTrue);
    }

    expect(gun.bullets, 0);
    expect(gun.shoot(), isFalse);
    expect(gun.bullets, 0);
  });

  test('reloads one bullet at a time up to the clip size', () {
    final gun = Gun()
      ..shoot()
      ..shoot();

    expect(gun.reload(), isTrue);
    expect(gun.bullets, Gun.clipSize - 1);
    expect(gun.reload(), isTrue);
    expect(gun.reload(), isFalse);
    expect(gun.bullets, Gun.clipSize);
  });

  test('tells listeners about every change of the clip', () {
    final reported = <int>[];
    final gun = Gun()..addClipListener(reported.add);

    gun
      ..shoot()
      ..reload()
      ..reload();

    expect(reported, [Gun.clipSize - 1, Gun.clipSize]);
  });

  test('refills the whole clip at once', () {
    final gun = Gun()
      ..shoot()
      ..shoot()
      ..shoot();
    final reported = <int>[];
    gun
      ..addClipListener(reported.add)
      ..refill()
      ..refill();

    expect(gun.bullets, Gun.clipSize);
    expect(reported, [Gun.clipSize]);
  });
}
