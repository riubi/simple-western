import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

import 'audio_backend.dart';

AudioBackend createAudioBackend() => _FlameAudioBackend();

/// Outside the browser flame_audio plays everything: the effects through
/// pre-created pools of players, so quick shots overlap, and the music
/// through its background player.
class _FlameAudioBackend implements AudioBackend {
  static const _minPoolPlayers = 2;
  static const _maxPoolPlayers = 5;

  final Map<String, AudioPool> _pools = {};

  @override
  Future<void> preload(
      {required List<String> effects, required List<String> music}) async {
    try {
      await FlameAudio.audioCache.loadAll([...effects, ...music]);
    } catch (error) {
      debugPrint('Could not preload audio: $error');
    }

    await Future.wait([for (final file in effects) _createPool(file)]);
  }

  @override
  void playEffect(String file, double volume) {
    final pool = _pools[file];
    if (pool == null) {
      return;
    }

    unawaited(pool.start(volume: volume));
  }

  @override
  void playMusic(String file, double volume) {
    final bgm = FlameAudio.bgm;
    if (bgm.isPlaying) {
      unawaited(bgm.stop());
    }
    unawaited(bgm.play(file, volume: volume));
  }

  @override
  void stopMusic() => unawaited(FlameAudio.bgm.stop());

  Future<void> _createPool(String file) async {
    try {
      _pools[file] = await FlameAudio.createPool(
        file,
        minPlayers: _minPoolPlayers,
        maxPlayers: _maxPoolPlayers,
      );
    } catch (error) {
      debugPrint('Could not create a pool for $file: $error');
    }
  }
}
