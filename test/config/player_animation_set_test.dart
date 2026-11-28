import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/player_animation_set.dart';

void main() {
  for (final (name, skin) in [
    ('first', PlayerAnimationSet.firstSkin()),
    ('second', PlayerAnimationSet.secondSkin()),
  ]) {
    group('$name skin', () {
      test('stands with all four idle frames', () {
        expect(skin.standingData.$2.frames, hasLength(4));
      });

      test('reloads holding the first shooting frame, with the gun low', () {
        expect(skin.reloadData.$1, skin.shootingData.$1);
        expect(
          skin.reloadData.$2.frames.map((frame) => frame.srcPosition),
          everyElement(Vector2.zero()),
        );
      });

      test('a reload loops from its second frame, so it needs two', () {
        expect(skin.reloadData.$2.frames, hasLength(2));
      });

      test('fires, steps and falls on frames that exist', () {
        expect(PlayerAnimationSet.shotFrame,
            lessThan(skin.shootingData.$2.frames.length));
        expect(PlayerAnimationSet.fallFrame,
            lessThan(skin.deathData.$2.frames.length));
        for (final frame in PlayerAnimationSet.stepFrames) {
          expect(frame, lessThan(skin.goingData.$2.frames.length));
        }
      });
    });
  }
}
