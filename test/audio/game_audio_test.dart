import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/audio/game_audio.dart';

void main() {
  test('effects requested before preloading are skipped quietly', () {
    final audio = GameAudio();

    expect(() => audio.play(Sound.hit), returnsNormally);
    expect(() => audio.playShot(Sound.shots), returnsNormally);
  });

  testWidgets('preloading never throws, even without audio support',
      (tester) async {
    // Tests have no audio plugin, so every load fails. Only the plugin's
    // event stream is stubbed, as it reports its error outside our code.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('xyz.luan/audioplayers.global/events'),
      (call) async => null,
    );
    final audio = GameAudio();

    await tester.runAsync(audio.preload);

    expect(() => audio.play(Sound.hit), returnsNormally);
  });

  test('a sound of several takes names a file for each', () {
    expect(Sound.hit.files, ['bullet-delivery.mp3']);
    expect(Sound.ricochet.files, hasLength(Sound.ricochet.takes));
    expect(Sound.ricochet.files.first, 'ricochet-1.mp3');
    expect(Sound.ricochet.files.last, 'ricochet-${Sound.ricochet.takes}.mp3');
    expect(() => GameAudio().play(Sound.ricochet), returnsNormally);
  });

  test('every sound file is in the assets', () {
    for (final sound in Sound.values) {
      for (final file in sound.files) {
        expect(File('assets/audio/$file').existsSync(), isTrue, reason: file);
      }
    }
  });

  test('music and sound are on by default', () {
    final audio = GameAudio();
    expect(audio.isMusicEnabled, isTrue);
    expect(audio.isSoundEnabled, isTrue);
  });
}
