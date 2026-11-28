import 'dart:io';
import 'dart:typed_data';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/player_animation_set.dart';

/// The width and height of a PNG, from its header.
(int, int) pngSize(String path) {
  final header = ByteData.sublistView(File(path).readAsBytesSync(), 16, 24);
  return (header.getUint32(0), header.getUint32(4));
}

double sum(Iterable<double> times) => times.fold(0, (a, b) => a + b);

void main() {
  group('timing the game depends on', () {
    test('a shot leaves .3s after the draw starts and .3s after the last', () {
      const times = PlayerAnimationSet.shootTimes;
      expect(sum(times.take(PlayerAnimationSet.shotFrame)), closeTo(.3, 1e-9));
      expect(sum(times.skip(1)), closeTo(.3, 1e-9));
    });

    test('a reload takes .3s and adds a cartridge every .15s after', () {
      const times = PlayerAnimationSet.reloadTimes;
      expect(sum(times), closeTo(.3, 1e-9));
      expect(sum(times.skip(1)), closeTo(.15, 1e-9));
    });

    test('a fighter is down well before the match ends a second later', () {
      const times = PlayerAnimationSet.deathTimes;
      expect(sum(times.take(PlayerAnimationSet.fallFrame)), lessThan(.7));
      expect(sum(times), lessThanOrEqualTo(1));
    });

    test('fires, steps and falls on frames that exist', () {
      expect(PlayerAnimationSet.shotFrame,
          lessThan(PlayerAnimationSet.shootTimes.length));
      expect(PlayerAnimationSet.fallFrame,
          lessThan(PlayerAnimationSet.deathTimes.length));
      for (final frame in PlayerAnimationSet.stepFrames) {
        expect(frame, lessThan(PlayerAnimationSet.runTimes.length));
      }
    });
  });

  for (final fighter in Fighter.values) {
    test('${fighter.name} has a sheet with a frame for every step', () {
      final set = PlayerAnimationSet.of(fighter);
      for (final (asset, data) in [
        set.standingData,
        set.goingData,
        set.shootingData,
        set.reloadData,
        set.deathData,
      ]) {
        final frames = data.frames.length;
        expect(pngSize('assets/images/$asset'), (frames * 32, 32),
            reason: asset);
        expect(data.frames.last.srcPosition, Vector2((frames - 1) * 32, 0));
      }
    });
  }
}
