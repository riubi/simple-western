import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/online_code.dart';
import 'package:simple_western/online/online_message.dart';

void main() {
  group('OnlineCode', () {
    const sdp = 'v=0\r\no=- 123 2 IN IP4 127.0.0.1\r\na=candidate:1 1 udp';

    test('a code makes the round trip', () {
      expect(
          OnlineCode.decode(
              OnlineCode.encode(sdp, OnlineCode.hostType), OnlineCode.hostType),
          sdp);
    });

    test('a code of the other type is rejected', () {
      expect(
          () => OnlineCode.decode(OnlineCode.encode(sdp, OnlineCode.hostType),
              OnlineCode.answerType),
          throwsFormatException);
    });

    test('rejects anything that is not a game code', () {
      expect(() => OnlineCode.decode('', OnlineCode.hostType),
          throwsFormatException);
      expect(() => OnlineCode.decode('hello', OnlineCode.hostType),
          throwsFormatException);
      expect(() => OnlineCode.decode('aGVsbG8=', OnlineCode.hostType),
          throwsFormatException);
    });
  });

  group('OnlineMessage', () {
    test('a snapshot makes the round trip, whatever order the states come in',
        () {
      final decoded = OnlineMessage.decode(OnlineMessage.encodeSnapshot(
          2,
          12.34,
          56.78,
          {ObjectState.right, ObjectState.up, ObjectState.shoot}));
      expect(decoded, isA<SnapshotMessage>());
      final snapshot = decoded as SnapshotMessage;
      expect(snapshot.player, 2);
      expect(snapshot.x, 12.3);
      expect(snapshot.y, 56.8);
      expect(snapshot.states,
          {ObjectState.up, ObjectState.right, ObjectState.shoot});
    });

    test('the same snapshot encodes to the same message', () {
      expect(
        OnlineMessage.encodeSnapshot(
            1, 1.0, 2.0, {ObjectState.right, ObjectState.up}),
        OnlineMessage.encodeSnapshot(
            1, 1.0, 2.0, {ObjectState.up, ObjectState.right}),
      );
    });

    test('a shot makes the round trip', () {
      final decoded =
          OnlineMessage.decode(OnlineMessage.encodeShoot(3, 12.34, 56.78, -1));
      expect(decoded, isA<ShootMessage>());
      final shot = decoded as ShootMessage;
      expect(shot.player, 3);
      expect(shot.x, 12.3);
      expect(shot.y, 56.8);
      expect(shot.direction, -1);
    });

    test('hit points make the round trip', () {
      final decoded = OnlineMessage.decode(OnlineMessage.encodeHp(1, 4));
      expect(decoded, isA<HpMessage>());
      expect((decoded as HpMessage).player, 1);
      expect(decoded.hp, 4);
    });

    test('a hello makes the round trip', () {
      final decoded = OnlineMessage.decode(OnlineMessage.encodeHello(2));
      expect(decoded, isA<HelloMessage>());
      expect((decoded as HelloMessage).peerId, 2);
    });

    test('a roster makes the round trip', () {
      const setup = MatchSetup(seed: 0, roster: [
        RosterEntry(
            id: 0,
            fighter: Fighter.drifter,
            team: 0,
            driver: MatchSetup.hostDriver),
        RosterEntry(
            id: 1,
            fighter: Fighter.outlaw,
            team: 1,
            driver: MatchSetup.botDriver),
        RosterEntry(id: 2, fighter: Fighter.sheriff, team: 1, driver: '1'),
      ]);
      final decoded = OnlineMessage.decode(OnlineMessage.encodeRoster(setup));
      expect(decoded, isA<RosterMessage>());
      final read = (decoded as RosterMessage).setup;
      expect(read.survival, isFalse);
      expect(read.roster.length, 3);
      expect(read.roster[2].id, 2);
      expect(read.roster[2].fighter, Fighter.sheriff);
      expect(read.roster[2].team, 1);
      expect(read.roster[2].driver, '1');
    });

    test('a start makes the round trip, with the setup inside', () {
      const setup = MatchSetup(seed: 42, survival: true, roster: [
        RosterEntry(
            id: 0,
            fighter: Fighter.drifter,
            team: 0,
            driver: MatchSetup.hostDriver),
        RosterEntry(id: 1, fighter: Fighter.bandit, team: 0, driver: '2'),
      ]);
      final decoded = OnlineMessage.decode(OnlineMessage.encodeStart(setup));
      expect(decoded, isA<StartMessage>());
      final read = (decoded as StartMessage).setup;
      expect(read.seed, 42);
      expect(read.survival, isTrue);
      expect(read.roster.length, 2);
      expect(read.roster[1].fighter, Fighter.bandit);
      expect(read.roster[1].driver, '2');
    });

    test('a rematch makes the round trip', () {
      final decoded = OnlineMessage.decode(OnlineMessage.encodeRematch(777));
      expect(decoded, isA<RematchMessage>());
      expect((decoded as RematchMessage).seed, 777);
    });

    test('a spawn makes the round trip', () {
      final decoded = OnlineMessage.decode(
          OnlineMessage.encodeSpawn(1000, Fighter.ranger, 799.95, 123.45));
      expect(decoded, isA<SpawnMessage>());
      final spawn = decoded as SpawnMessage;
      expect(spawn.id, 1000);
      expect(spawn.fighter, Fighter.ranger);
      expect(spawn.x, 800.0);
      expect(spawn.y, 123.5);
    });

    test('a wave makes the round trip', () {
      final decoded = OnlineMessage.decode(OnlineMessage.encodeWave(3, 11));
      expect(decoded, isA<WaveMessage>());
      final wave = decoded as WaveMessage;
      expect(wave.wave, 3);
      expect(wave.kills, 11);
    });

    test('broken and unknown messages are ignored', () {
      expect(OnlineMessage.decode(''), isNull);
      expect(OnlineMessage.decode('not json'), isNull);
      expect(OnlineMessage.decode('{"t":"mystery"}'), isNull);
      expect(OnlineMessage.decode('{"t":"u","i":0,"x":"left","y":2,"v":[]}'),
          isNull);
      expect(OnlineMessage.decode('{"t":"u","i":0,"x":1,"y":2}'), isNull);
      expect(OnlineMessage.decode('{"t":"f","i":0,"x":1,"y":2,"d":"left"}'),
          isNull);
      expect(OnlineMessage.decode('{"t":"h","i":1,"v":"four"}'), isNull);
      expect(OnlineMessage.decode('{"t":"u","x":1,"y":2,"v":["up"]}'), isNull);
    });
  });

  group('MatchSetup', () {
    const oneEach = MatchSetup(seed: 1, roster: [
      RosterEntry(
          id: 0,
          fighter: Fighter.drifter,
          team: 0,
          driver: MatchSetup.hostDriver),
      RosterEntry(
          id: 1,
          fighter: Fighter.outlaw,
          team: 1,
          driver: MatchSetup.botDriver),
    ]);

    test('a setup makes the round trip', () {
      final read = MatchSetup.fromJson(oneEach.toJson());
      expect(read.seed, 1);
      expect(read.roster.length, 2);
      expect(read.roster[0].fighter, Fighter.drifter);
      expect(read.roster[1].driver, MatchSetup.botDriver);
    });

    test('added fighters go to the smaller team and get fresh looks', () {
      final grown = oneEach.added(MatchSetup.botDriver);
      expect(grown.roster.length, 3);
      // On a tie the right team gets the new fighter.
      expect(grown.roster.last.team, 1);
      expect(grown.roster.last.fighter, isNot(Fighter.drifter));
      expect(grown.roster.last.fighter, isNot(Fighter.outlaw));

      final bigger = grown.added(MatchSetup.botDriver);
      expect(bigger.roster.last.team, 0);
    });

    test('a full setup adds nobody', () {
      var setup = oneEach;
      for (var i = 0; i < 10; i++) {
        setup = setup.added(MatchSetup.botDriver);
      }
      expect(setup.roster.length, MatchSetup.maxPerTeam * 2);
      expect(setup.fightersIn(0), MatchSetup.maxPerTeam);
      expect(setup.fightersIn(1), MatchSetup.maxPerTeam);
      expect(setup.isFull, isTrue);
    });

    test('a survival fills up on its one team alone', () {
      var setup = const MatchSetup(seed: 1, survival: true, roster: [
        RosterEntry(
            id: 0,
            fighter: Fighter.drifter,
            team: 0,
            driver: MatchSetup.hostDriver),
      ]);
      expect(setup.isFull, isFalse);
      for (var i = 0; i < 10; i++) {
        setup = setup.added(MatchSetup.hostDriver, team: 0);
      }
      expect(setup.roster.length, MatchSetup.maxPerTeam);
      expect(setup.isFull, isTrue);
    });

    test('canStart needs a fighter in each team', () {
      expect(oneEach.canStart, isTrue);
      expect(oneEach.removed(1).canStart, isFalse);
    });

    test('cycling a fighter wraps around', () {
      var setup = oneEach;
      for (var i = 0; i < Fighter.values.length; i++) {
        setup = setup.cycledFighter(0);
      }
      expect(setup.roster.first.fighter, Fighter.drifter);
    });

    test('a rematch keeps the roster and the mode, and takes a fresh seed', () {
      const coop = MatchSetup(seed: 1, survival: true, roster: [
        RosterEntry(
            id: 0,
            fighter: Fighter.drifter,
            team: 0,
            driver: MatchSetup.hostDriver),
      ]);
      final next = coop.withSeed(99);
      expect(next.seed, 99);
      expect(next.roster, coop.roster);
      expect(next.survival, isTrue);
      expect(oneEach.withSeed(2).survival, isFalse);
    });

    test('toSurvival gathers everyone in one team, the people first', () {
      const setup = MatchSetup(seed: 1, roster: [
        RosterEntry(
            id: 0,
            fighter: Fighter.drifter,
            team: 0,
            driver: MatchSetup.hostDriver),
        RosterEntry(
            id: 1,
            fighter: Fighter.outlaw,
            team: 1,
            driver: MatchSetup.botDriver),
        RosterEntry(
            id: 2,
            fighter: Fighter.sheriff,
            team: 1,
            driver: MatchSetup.botDriver),
      ]);
      final coop = setup.toSurvival();
      expect(coop.survival, isTrue);
      expect(coop.fightersIn(1), 0);
      expect(coop.roster.first.driver, MatchSetup.hostDriver);
      // Only as many bots as the arena holds past the people.
      var crowd = coop;
      for (var i = 0; i < 10; i++) {
        crowd = crowd.added(MatchSetup.botDriver);
      }
      expect(crowd.toSurvival().roster.length, MatchSetup.maxPerTeam);
    });

    test('toSurvival leaves a roster whose people alone do not fit', () {
      var setup = oneEach;
      for (var i = 0; i < 7; i++) {
        setup = setup.added('$i');
      }
      expect(setup.toSurvival(), same(setup));
    });

    test('toDuel gives a botless right team one bot', () {
      final coop = oneEach.removed(1).toSurvival();
      final duel = coop.toDuel();
      expect(duel.survival, isFalse);
      expect(duel.canStart, isTrue);
      expect(duel.roster.last.driver, MatchSetup.botDriver);
    });
  });
}
