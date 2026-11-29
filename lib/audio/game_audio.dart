import 'dart:async';
import 'dart:math';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

/// Short sound effects, played through pre-created audio pools.
enum Sound {
  shot1('bullet-1.mp3'),
  shot2('bullet-2.mp3'),
  shot3('bullet-3.mp3'),
  shot4('bullet-4.mp3'),
  hit('bullet-delivery.mp3'),
  reload('gun-reload.mp3'),
  emptyClip('gun-empty-clip.mp3'),
  death('man-death.mp3');

  const Sound(this.file);

  final String file;

  /// Shot samples. The last one is the main shot sound.
  static const shots = [shot1, shot2, shot3, shot4];
}

/// Background music tracks.
enum Music {
  intro('intro.mp3', .55),
  lobby('lobby.mp3', .28),
  match('match.mp3', .30);

  const Music(this.file, this.volume);

  final String file;
  final double volume;
}

/// Plays music and sound effects. The game owns a single instance.
class GameAudio {
  static const _effectsVolume = .65;
  static const _minPoolPlayers = 2;
  static const _maxPoolPlayers = 5;

  final Random _random;
  final Map<Sound, AudioPool> _pools = {};
  bool _enabled = true;

  /// The last music asked for, so turning the sound back on can resume it.
  Music? _music;

  GameAudio({Random? random}) : _random = random ?? Random();

  bool get isEnabled => _enabled;

  /// Loads every file and creates a pool per sound effect.
  ///
  /// Never throws: the game runs silently if audio is unavailable. Effects
  /// requested before this completes are skipped.
  Future<void> preload() async {
    try {
      await FlameAudio.audioCache.loadAll([
        for (final sound in Sound.values) sound.file,
        for (final track in Music.values) track.file,
      ]);
    } catch (error) {
      debugPrint('Could not preload audio: $error');
    }

    await Future.wait([for (final sound in Sound.values) _createPool(sound)]);
  }

  void play(Sound sound) {
    final pool = _pools[sound];
    if (!_enabled || pool == null) {
      return;
    }

    unawaited(pool.start(volume: _effectsVolume));
  }

  /// Plays a shot: mostly the main sample, sometimes one of the others.
  void playShot() {
    final roll = _random.nextInt(Sound.shots.length * 2);
    play(Sound.shots[min(roll, Sound.shots.length - 1)]);
  }

  void playMusic(Music track) {
    _music = track;
    if (!_enabled) {
      return;
    }

    final bgm = FlameAudio.bgm;
    if (bgm.isPlaying) {
      unawaited(bgm.stop());
    }
    unawaited(bgm.play(track.file, volume: track.volume));
  }

  Future<void> _createPool(Sound sound) async {
    try {
      _pools[sound] = await FlameAudio.createPool(
        sound.file,
        minPlayers: _minPoolPlayers,
        maxPlayers: _maxPoolPlayers,
      );
    } catch (error) {
      debugPrint('Could not create a pool for ${sound.file}: $error');
    }
  }

  void toggle() {
    _enabled = !_enabled;
    if (!_enabled) {
      unawaited(FlameAudio.bgm.stop());
      return;
    }

    final music = _music;
    if (music != null) {
      playMusic(music);
    }
  }
}
