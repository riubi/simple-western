import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/config/weapon.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/online_code.dart';
import 'package:simple_western/online/online_message.dart';

void main() {
  group('OnlineCode', () {
    const sdp = 'v=0\r\no=- 123 2 IN IP4 127.0.0.1\r\na=candidate:1 1 udp';

    /// A session description the way Chrome writes one, with an mDNS host
    /// candidate hiding the address and a server-reflexive one naming it.
    const chromeSdp = 'v=0\r\n'
        'o=- 7629883807707759330 2 IN IP4 127.0.0.1\r\n'
        's=-\r\n'
        't=0 0\r\n'
        'a=group:BUNDLE 0\r\n'
        'a=extmap-allow-mixed\r\n'
        'a=msid-semantic: WMS\r\n'
        'm=application 57242 UDP/DTLS/SCTP webrtc-datachannel\r\n'
        'c=IN IP4 93.125.107.254\r\n'
        'a=candidate:2329983588 1 udp 2113937151 '
        '17ed84ba-ca3d-4892-8abc-def012345678.local 57242 typ host '
        'generation 0 network-id 1\r\n'
        'a=candidate:3340329988 1 udp 1677729535 93.125.107.254 57242 '
        'typ srflx raddr 0.0.0.0 rport 0 generation 0\r\n'
        'a=ice-ufrag:9CXY\r\n'
        'a=ice-pwd:JU2yeywnhDSA5+FzBsaTJvRV\r\n'
        'a=ice-options:trickle\r\n'
        'a=fingerprint:sha-256 3F:89:57:C9:3A:6E:F0:D4:F8:00:11:22:33:44'
        ':55:66:77:88:99:AA:BB:CC:DD:EE:FF:01:23:45:67:89:AB:CD\r\n'
        'a=setup:actpass\r\n'
        'a=mid:0\r\n'
        'a=sctp-port:5000\r\n'
        'a=max-message-size:262144\r\n';

    test('a code makes the round trip', () {
      expect(
          OnlineCode.decode(
              OnlineCode.encode(sdp, OnlineCode.hostType), OnlineCode.hostType),
          sdp);
    });

    test('a real session description packs short and rebuilds whole', () {
      final code = OnlineCode.encode(chromeSdp, OnlineCode.hostType);
      expect(code.length, lessThan(250));

      final rebuilt = OnlineCode.decode(code, OnlineCode.hostType);
      expect(rebuilt, contains('a=ice-ufrag:9CXY'));
      expect(rebuilt, contains('a=ice-pwd:JU2yeywnhDSA5+FzBsaTJvRV'));
      expect(rebuilt, contains('a=fingerprint:sha-256 3F:89:57:C9'));
      expect(rebuilt, contains('a=setup:actpass'));
      expect(
          rebuilt,
          contains('a=candidate:2329983588 1 udp 2113937151 '
              '17ed84ba-ca3d-4892-8abc-def012345678.local 57242 typ host'));
      expect(
          rebuilt,
          contains('a=candidate:3340329988 1 udp 1677729535 '
              '93.125.107.254 57242 typ srflx raddr 0.0.0.0 rport 0'));
    });

    test('a code carries the mailbox secret along', () {
      final secret = Uint8List.fromList(List.generate(16, (i) => i * 7));
      final packed = OnlineCode.read(
          OnlineCode.encode(chromeSdp, OnlineCode.hostType, mailbox: secret),
          OnlineCode.hostType);
      expect(packed.mailbox, secret);
      expect(
          packed.sdp,
          OnlineCode.decode(OnlineCode.encode(chromeSdp, OnlineCode.hostType),
              OnlineCode.hostType));

      // A session description the packer doesn't know goes as JSON.
      final json = OnlineCode.read(
          OnlineCode.encode(sdp, OnlineCode.hostType, mailbox: secret),
          OnlineCode.hostType);
      expect(json.mailbox, secret);
      expect(json.sdp, sdp);
    });

    test('a code without a mailbox has none', () {
      expect(
          OnlineCode.read(OnlineCode.encode(chromeSdp, OnlineCode.hostType),
                  OnlineCode.hostType)
              .mailbox,
          isNull);
      expect(
          OnlineCode.read(OnlineCode.encode(sdp, OnlineCode.hostType),
                  OnlineCode.hostType)
              .mailbox,
          isNull);
    });

    test('the mailbox rides after all that older copies read', () {
      final secret = Uint8List(16);
      final without =
          base64Url.decode(OnlineCode.encode(chromeSdp, OnlineCode.hostType));
      final withMailbox = base64Url.decode(
          OnlineCode.encode(chromeSdp, OnlineCode.hostType, mailbox: secret));
      // Older copies read the bytes of a code without one, and stop there.
      expect(withMailbox.sublist(0, without.length), without);
      expect(withMailbox.length, without.length + 2 + secret.length);
    });

    test('a cut-off mailbox is none, the code still good', () {
      final bytes = base64Url.decode(OnlineCode.encode(
          chromeSdp, OnlineCode.hostType,
          mailbox: Uint8List(16)));
      final cut = base64Url.encode(bytes.sublist(0, bytes.length - 4));
      final read = OnlineCode.read(cut, OnlineCode.hostType);
      expect(read.mailbox, isNull);
      expect(read.sdp, contains('a=ice-ufrag:9CXY'));
    });

    test('a packed answer answers as active', () {
      final code = OnlineCode.encode(chromeSdp, OnlineCode.answerType);
      expect(OnlineCode.decode(code, OnlineCode.answerType),
          contains('a=setup:active'));
    });

    test('tcp candidates stay out of the code', () {
      final withTcp = chromeSdp.replaceAll(
          'a=ice-ufrag:',
          'a=candidate:9 1 tcp 1518280447 192.0.2.1 9 typ host '
              'tcptype active generation 0\r\n'
              'a=ice-ufrag:');
      final rebuilt = OnlineCode.decode(
          OnlineCode.encode(withTcp, OnlineCode.hostType), OnlineCode.hostType);
      expect(rebuilt, isNot(contains(' tcp ')));
      expect(rebuilt, contains('93.125.107.254'));
    });

    test('a code of the other type is rejected', () {
      expect(
          () => OnlineCode.decode(OnlineCode.encode(sdp, OnlineCode.hostType),
              OnlineCode.answerType),
          throwsFormatException);
      expect(
          () => OnlineCode.decode(
              OnlineCode.encode(chromeSdp, OnlineCode.hostType),
              OnlineCode.answerType),
          throwsFormatException);
    });

    test('a code of another protocol is turned away', () {
      // The short one goes as JSON, the real one packed.
      for (final description in [sdp, chromeSdp]) {
        final bytes = base64Url
            .decode(OnlineCode.encode(description, OnlineCode.hostType));
        final other = bytes[0] == '{'.codeUnitAt(0)
            ? base64Url.encode(utf8.encode(utf8
                .decode(bytes)
                .replaceFirst('"p":${OnlineMessage.protocol}', '"p":99')))
            : base64Url.encode([bytes[0], 99, ...bytes.skip(2)]);
        expect(() => OnlineCode.decode(other, OnlineCode.hostType),
            throwsA(isA<OtherVersionCode>()));
      }
    });

    test('a code from before the protocol is turned away', () {
      // A packed code without the protocol, and the old JSON one.
      final bytes =
          base64Url.decode(OnlineCode.encode(chromeSdp, OnlineCode.hostType));
      final packed = base64Url.encode([2, ...bytes.skip(2)]);
      final json = base64Url.encode(utf8
          .encode(jsonEncode({'v': 1, 't': OnlineCode.hostType, 'sdp': sdp})));
      for (final code in [packed, json]) {
        expect(() => OnlineCode.decode(code, OnlineCode.hostType),
            throwsA(isA<OtherVersionCode>()));
      }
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
      final decoded = OnlineMessage.decode(
          OnlineMessage.encodeShoot(3, 12.34, 56.78, -1, 1 << 30));
      expect(decoded, isA<ShootMessage>());
      final shot = decoded as ShootMessage;
      expect(shot.player, 3);
      expect(shot.x, 12.3);
      expect(shot.y, 56.8);
      expect(shot.direction, -1);
      expect(shot.seed, 1 << 30);
    });

    test('a shot from a peer that sends no seed comes without one', () {
      final shot =
          OnlineMessage.decode('{"t":"f","i":3,"x":12.3,"y":56.8,"d":-1}')
              as ShootMessage?;
      expect(shot?.seed, isNull);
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
        RosterEntry(
            id: 2,
            fighter: Fighter.sheriff,
            weapon: Weapon.shotgun,
            team: 1,
            driver: '1'),
      ]);
      final decoded = OnlineMessage.decode(OnlineMessage.encodeRoster(setup));
      expect(decoded, isA<RosterMessage>());
      final read = (decoded as RosterMessage).setup;
      expect(read.survival, isFalse);
      expect(read.roster.length, 3);
      expect(read.roster[2].id, 2);
      expect(read.roster[2].fighter, Fighter.sheriff);
      expect(read.roster[2].weapon, Weapon.shotgun);
      expect(read.roster[0].weapon, Weapon.revolver);
      expect(read.roster[2].team, 1);
      expect(read.roster[2].driver, '1');
    });

    test('a start makes the round trip, with the setup inside', () {
      const setup = MatchSetup(seed: 42, mode: MatchMode.survival, roster: [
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
      final decoded = OnlineMessage.decode(OnlineMessage.encodeSpawn(
          1000, Fighter.ranger, 799.95, 123.45,
          weapon: Weapon.revolver, hp: 3));
      expect(decoded, isA<SpawnMessage>());
      final spawn = decoded as SpawnMessage;
      expect(spawn.id, 1000);
      expect(spawn.fighter, Fighter.ranger);
      expect(spawn.x, 800.0);
      expect(spawn.y, 123.5);
      expect(spawn.weapon, Weapon.revolver);
      expect(spawn.hp, 3);
      expect(spawn.isBoss, isFalse);
    });

    test("a boss's spawn carries its gun, its health and its phrase", () {
      final spawn = OnlineMessage.decode(OnlineMessage.encodeSpawn(
          1004, Fighter.outlaw, 800, 200,
          weapon: Weapon.shotgun, hp: 12, phrase: 2)) as SpawnMessage;
      expect(spawn.weapon, Weapon.shotgun);
      expect(spawn.hp, 12);
      expect(spawn.isBoss, isTrue);
      expect(spawn.phrase, 2);
    });

    test('a spawn without its gun or health is ignored', () {
      expect(
          OnlineMessage.decode(
              '{"t":"sp","i":1000,"f":"ranger","x":800,"y":100}'),
          isNull);
      expect(
          OnlineMessage.decode('{"t":"sp","i":1000,"f":"ranger","x":800,'
              '"y":100,"w":"cannon","h":3}'),
          isNull);
    });

    test('a throw makes the round trip', () {
      final thrown = OnlineMessage.decode(
              OnlineMessage.encodeThrow(2, 101.26, 55.5, 251.31, 79.99))
          as ThrowMessage;
      expect(thrown.player, 2);
      expect((thrown.x, thrown.y), (101.3, 55.5));
      expect((thrown.toX, thrown.toY), (251.3, 80.0));
    });

    test("a guest's rematch request makes the round trip", () {
      final request =
          OnlineMessage.decode(OnlineMessage.encodeRematchRequest(42));
      expect(request, isA<RematchRequestMessage>());
      expect((request as RematchRequestMessage).seed, 42);
    });

    test('a wave makes the round trip', () {
      final decoded = OnlineMessage.decode(OnlineMessage.encodeWave(3, 11));
      expect(decoded, isA<WaveMessage>());
      final wave = decoded as WaveMessage;
      expect(wave.wave, 3);
      expect(wave.kills, 11);
    });

    test("the railroad's clock makes the round trip", () {
      final decoded = OnlineMessage.decode(OnlineMessage.encodeClock(12.34567));
      expect(decoded, isA<ClockMessage>());
      expect((decoded as ClockMessage).time, closeTo(12.346, 1e-9));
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

    test('a fighter from a peer that knows no guns carries the revolver', () {
      final entry = RosterEntry.fromJson(
          {'i': 3, 'f': 'ranger', 't': 0, 'd': MatchSetup.botDriver});
      expect(entry.fighter, Fighter.ranger);
      expect(entry.weapon, Weapon.revolver);
    });

    test('cycling a gun changes that fighter alone, round all the guns', () {
      final cycled = oneEach.cycledWeapon(1);
      expect(cycled.roster[0].weapon, Weapon.revolver);
      expect(cycled.roster[1].weapon, Weapon.shotgun);
      expect(cycled.roster[1].fighter, Fighter.outlaw);

      var setup = oneEach;
      for (var i = 0; i < Weapon.values.length; i++) {
        setup = setup.cycledWeapon(1);
      }
      expect(setup.roster[1].weapon, Weapon.revolver);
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
      var setup = const MatchSetup(seed: 1, mode: MatchMode.survival, roster: [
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

    test('a duel keeps each fighter in its team, a survival in the left', () {
      final right = oneEach.roster.firstWhere((entry) => entry.team == 1);
      expect(oneEach.teamOf(right), Team.right);
      expect(
          MatchSetup(seed: 1, mode: MatchMode.survival, roster: oneEach.roster)
              .teamOf(right),
          Team.left);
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
      const coop = MatchSetup(seed: 1, mode: MatchMode.survival, roster: [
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

    group('at night', () {
      final twoPeople = oneEach.added(MatchSetup.hostDriver, team: 1);

      test('the people fight in the left team and the bots in the right', () {
        final night = twoPeople.toNight();
        expect(night.night, isTrue);
        expect(night.canStart, isTrue);
        for (final entry in night.roster) {
          expect(entry.team, entry.driver == MatchSetup.botDriver ? 1 : 0);
        }
      });

      test('a survival turns its bots against the people', () {
        final night = oneEach.toSurvival().toNight();
        expect(night.roster.where((e) => e.team == 1).single.driver,
            MatchSetup.botDriver);
      });

      test('a bot joins the right team, a person the left, and stays', () {
        var night = oneEach.toNight();
        night = night.added(MatchSetup.botDriver);
        expect(night.roster.last.team, 1);
        night = night.added(MatchSetup.hostDriver);
        final person = night.roster.last;
        expect(person.team, 0);
        expect(night.movedToOtherTeam(person.id).roster.last.team, 0);

        final bot = night.roster[1];
        expect(night.movedToOtherTeam(bot.id).roster[1].team, 0);
      });

      test('a person finds no room once the left team is full', () {
        var night = oneEach.toNight();
        for (var i = 1; i < MatchSetup.maxPerTeam; i++) {
          night = night.added(MatchSetup.hostDriver);
        }
        expect(night.hasRoomFor(MatchSetup.hostDriver), isFalse);
        expect(night.hasRoomFor(MatchSetup.botDriver), isTrue);
        expect(night.added(MatchSetup.hostDriver), same(night));
      });

      test('a night setup makes the round trip, and an old one reads as before',
          () {
        expect(MatchSetup.fromJson(oneEach.toNight().toJson()).night, isTrue);
        final old = oneEach.toSurvival().toJson()..remove('m');
        expect(MatchSetup.fromJson(old).survival, isTrue);
      });

      test('the switch goes through every mode and back', () {
        var setup = oneEach;
        for (final mode in [
          MatchMode.survival,
          MatchMode.night,
          MatchMode.duel,
        ]) {
          setup = setup.to(mode);
          expect(setup.mode, mode);
          // A survival's one team starts on its own.
          expect(setup.survival || setup.canStart, isTrue);
        }
      });
    });
  });
}
