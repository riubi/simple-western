import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/online/online_code.dart';
import 'package:simple_western/online/online_message.dart';

void main() {
  group('OnlineCode', () {
    const sdp = 'v=0\r\no=- 123 2 IN IP4 127.0.0.1\r\na=candidate:1 1 udp';

    test('a code makes the round trip, with the seed when given', () {
      final withSeed = OnlineCode.decode(OnlineCode.encode(sdp, seed: 42));
      expect(withSeed.sdp, sdp);
      expect(withSeed.seed, 42);

      final withoutSeed = OnlineCode.decode(OnlineCode.encode(sdp));
      expect(withoutSeed.sdp, sdp);
      expect(withoutSeed.seed, isNull);
    });

    test('rejects anything that is not a game code', () {
      expect(() => OnlineCode.decode(''), throwsFormatException);
      expect(() => OnlineCode.decode('hello'), throwsFormatException);
      expect(() => OnlineCode.decode('aGVsbG8='), throwsFormatException);
    });
  });

  group('OnlineMessage', () {
    test('states make the round trip, whatever order they come in', () {
      final decoded = OnlineMessage.decode(OnlineMessage.encodeStates(
          {ObjectState.right, ObjectState.up, ObjectState.shoot}));
      expect(decoded, isA<StatesMessage>());
      expect((decoded as StatesMessage).states,
          {ObjectState.up, ObjectState.right, ObjectState.shoot});
    });

    test('the same states encode to the same message', () {
      expect(
        OnlineMessage.encodeStates({ObjectState.right, ObjectState.up}),
        OnlineMessage.encodeStates({ObjectState.up, ObjectState.right}),
      );
    });

    test('a position makes the round trip, rounded to a pixel tenth', () {
      final decoded =
          OnlineMessage.decode(OnlineMessage.encodePosition(12.34, 56.78));
      expect(decoded, isA<PositionMessage>());
      expect((decoded as PositionMessage).x, 12.3);
      expect(decoded.y, 56.8);
    });

    test('hit points make the round trip', () {
      final decoded = OnlineMessage.decode(OnlineMessage.encodeHp(4));
      expect(decoded, isA<HpMessage>());
      expect((decoded as HpMessage).hp, 4);
    });

    test('broken and unknown messages are ignored', () {
      expect(OnlineMessage.decode(''), isNull);
      expect(OnlineMessage.decode('not json'), isNull);
      expect(OnlineMessage.decode('{"t":"mystery"}'), isNull);
      expect(OnlineMessage.decode('{"t":"p","x":"left"}'), isNull);
      expect(OnlineMessage.decode('{"t":"h","v":"four"}'), isNull);
    });
  });
}
