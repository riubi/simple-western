import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/config/weapon.dart';

import '../png.dart';

double sum(Iterable<double> times) => times.fold(0, (a, b) => a + b);

void main() {
  group('timing the game depends on', () {
    test('a revolver shot leaves .3s after the draw starts and the last', () {
      final times = Weapon.revolver.shootTimes;
      expect(sum(times.take(PlayerAnimationSet.shotFrame)), closeTo(.3, 1e-9));
      expect(sum(times.skip(1)), closeTo(.3, 1e-9));
    });

    test('a revolver reload takes .3s and adds a cartridge every .15s after',
        () {
      final times = Weapon.revolver.reloadTimes;
      expect(sum(times), closeTo(.3, 1e-9));
      expect(sum(times.skip(1)), closeTo(.15, 1e-9));
    });

    test('a shotgun shoots and reloads slower than a revolver', () {
      final shotgun = Weapon.shotgun;
      final revolver = Weapon.revolver;
      expect(sum(shotgun.shootTimes.skip(1)),
          greaterThan(sum(revolver.shootTimes.skip(1))));
      expect(sum(shotgun.reloadTimes.skip(1)),
          greaterThan(sum(revolver.reloadTimes.skip(1))));
    });

    test('a fighter is down well before the match ends a second later', () {
      const times = PlayerAnimationSet.deathTimes;
      expect(sum(times.take(PlayerAnimationSet.fallFrame)), lessThan(.7));
      expect(sum(times), lessThanOrEqualTo(1));
    });

    test('fires, steps and falls on frames that exist', () {
      for (final weapon in Weapon.values) {
        expect(PlayerAnimationSet.shotFrame, lessThan(weapon.shootTimes.length),
            reason: '$weapon');
      }
      expect(PlayerAnimationSet.fallFrame,
          lessThan(PlayerAnimationSet.deathTimes.length));
      for (final frame in PlayerAnimationSet.stepFrames) {
        expect(frame, lessThan(PlayerAnimationSet.runTimes.length));
      }
    });
  });

  for (final weapon in Weapon.values) {
    test('the ${weapon.name} shows in every animation but the death', () {
      final set = PlayerAnimationSet.of(Fighter.drifter,
          team: Team.left, weapon: weapon);
      expect(set.weapon, weapon);
      for (final sheets in [
        set.standing,
        set.going,
        set.shooting,
        set.reload
      ]) {
        expect(sheets.gun, startsWith('weapons/${weapon.name}-'));
      }
      expect(set.death.gun, isNull);
    });
  }

  test('a long gun is shot in both hands, a revolver in one', () {
    expect(Weapon.shotgun.twoHanded, isTrue);
    expect(Weapon.revolver.twoHanded, isFalse);
    for (final weapon in Weapon.values) {
      final shooting = PlayerAnimationSet.of(Fighter.drifter,
              team: Team.left, weapon: weapon)
          .shooting;
      expect(
          shooting.fighter,
          weapon.twoHanded
              ? 'fighters/drifter-blue-shoot-two-handed.png'
              : 'fighters/drifter-blue-shoot.png');
      // The gun's own sheet is drawn for the pose it is shot in.
      expect(shooting.gun, 'weapons/${weapon.name}-shoot.png');
    }
  });

  test('a fighter wears its team\'s colours, the gun none', () {
    final left = PlayerAnimationSet.of(Fighter.sheriff, team: Team.left);
    final right = PlayerAnimationSet.of(Fighter.sheriff, team: Team.right);
    expect(left.team, Team.left);
    expect(left.standing.fighter, 'fighters/sheriff-blue-idle.png');
    expect(right.death.fighter, 'fighters/sheriff-red-death.png');
    expect(left.standing.gun, right.standing.gun);
  });

  test('a roster numbers the left team 0', () {
    expect(Team.of(0), Team.left);
    expect(Team.of(1), Team.right);
  });

  test('each team fights the other and goes by its colour', () {
    expect(Team.left.opponent, Team.right);
    expect(Team.right.opponent, Team.left);
    expect(Team.left.title, 'BLUE TEAM');
    expect(Team.right.title, 'RED TEAM');
  });

  for (final (fighter, team) in [
    for (final fighter in Fighter.values)
      for (final team in Team.values) (fighter, team)
  ]) {
    for (final weapon in Weapon.values) {
      test(
          '${fighter.name} of the ${team.name} team with the ${weapon.name} '
          'has a frame for every step', () {
        final set = PlayerAnimationSet.of(fighter, team: team, weapon: weapon);
        for (final (:fighter, :gun, :data) in set.all) {
          final frames = data.frames.length;
          for (final sheet in [fighter, if (gun != null) gun]) {
            expect(pngSize('assets/images/$sheet'), (frames * 32, 32),
                reason: sheet);
          }
          expect(data.frames.last.srcPosition, Vector2((frames - 1) * 32, 0));
        }
      });
    }
  }
}
