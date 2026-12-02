import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/rooms.dart';

void main() {
  group('RoomCode', () {
    test('a code is six of the letters and digits that read apart', () {
      final random = Random(7);
      for (var i = 0; i < 200; i++) {
        final code = RoomCode.generate(random);
        expect(code, matches(RegExp(r'^[0-9A-HJKMNP-TV-Z]{6}$')));
      }
    });

    test('a typed code reads like the shown one', () {
      expect(RoomCode.normalize(' k7q-m2x '), 'K7QM2X');
      // The letters taken for digits are the digits.
      expect(RoomCode.normalize('o1l-iO0'), '011100');
      expect(RoomCode.format('K7QM2X'), 'K7Q-M2X');
      expect(RoomCode.normalize(RoomCode.format('K7QM2X')), 'K7QM2X');
    });
  });

  group('RoomNote', () {
    test('every note makes the round trip', () {
      final knock = RoomNote.decode(RoomNote.knock('K7QM2X'));
      expect((knock! as Knock).code, 'K7QM2X');
      final answer = RoomNote.decode(RoomNote.answer('AbC-_1'));
      expect((answer! as Answer).code, 'AbC-_1');
      final offer = RoomNote.decode(RoomNote.offer('AbC-_1'));
      expect((offer! as Offer).code, 'AbC-_1');
      expect(RoomNote.decode(RoomNote.wrongCode), isA<WrongCode>());
      expect(RoomNote.decode(RoomNote.full), isA<Full>());
      expect(RoomNote.decode('hello'), isNull);
    });
  });

  group('RoomListing', () {
    final key = 'A' * 87;
    Map<String, Object?> json({
      Object? id = '3fa9c0ffee000001',
      Object? mode = 'duel',
      Object? players = 1,
      Object? capacity = 8,
      Object? hostKey,
    }) =>
        {
          'id': id,
          'mode': mode,
          'players': players,
          'capacity': capacity,
          'key': hostKey ?? key,
        };

    test('a listing reads whole', () {
      final listing = RoomListing.fromJson(json(mode: 'survival'))!;
      expect(listing.id, '3fa9c0ffee000001');
      expect(listing.tag, '3FA9C0FF');
      expect(listing.info,
          const RoomInfo(survival: true, players: 1, capacity: 8));
      expect(listing.hostKey, key);
    });

    test('a listing this game did not make is none', () {
      expect(RoomListing.fromJson('room'), isNull);
      expect(RoomListing.fromJson(json(id: '../etc/passwd')), isNull);
      expect(RoomListing.fromJson(json(id: '3FA9C0FFEE000001')), isNull);
      expect(RoomListing.fromJson(json(mode: 'deathmatch')), isNull);
      expect(RoomListing.fromJson(json(players: 9)), isNull);
      expect(RoomListing.fromJson(json(players: -1)), isNull);
      expect(RoomListing.fromJson(json(capacity: 99)), isNull);
      expect(RoomListing.fromJson(json(capacity: '8')), isNull);
      expect(RoomListing.fromJson(json(hostKey: 'short')), isNull);
      expect(RoomListing.fromJson(json(hostKey: '${'A' * 86}<')), isNull);
    });
  });

  group('RoomInfo', () {
    const host = RosterEntry(
        id: 0,
        fighter: Fighter.drifter,
        team: 0,
        driver: MatchSetup.hostDriver);

    test('the seats are the arena\'s', () {
      expect(RoomInfo.of(const MatchSetup(seed: 0, roster: [host])),
          const RoomInfo(survival: false, players: 1, capacity: 8));
      expect(
          RoomInfo.of(const MatchSetup(
              seed: 0, roster: [host], mode: MatchMode.survival)),
          const RoomInfo(survival: true, players: 1, capacity: 4));
    });
  });
}
