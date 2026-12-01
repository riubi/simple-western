import 'dart:math';

import 'package:simple_western/audio/audio_backend.dart';

/// Short sound effects, each with its own loudness.
enum Sound {
  shot1('bullet-1.mp3', .7),
  shot2('bullet-2.mp3', .7),
  shot3('bullet-3.mp3', .7),
  shot4('bullet-4.mp3', .85),
  shotgun('shotgun.mp3', .9),
  hit('bullet-delivery.mp3', .75),
  reload('gun-reload.mp3', .45),
  emptyClip('gun-empty-clip.mp3', .55),
  death('man-death.mp3', .9),
  explosion('explosion.mp3', .9);

  const Sound(this.file, this.volume);

  final String file;
  final double volume;

  /// The revolver's shot samples. The last one is the main shot sound.
  static const shots = [shot1, shot2, shot3, shot4];
}

/// Background music tracks.
enum Music {
  intro('intro.mp3', .4),
  lobby('lobby.mp3', .22),
  match('match.mp3', .25);

  const Music(this.file, this.volume);

  final String file;
  final double volume;
}

/// Plays music and sound effects. The game owns a single instance. Music
/// and effects switch on and off separately.
class GameAudio {
  final Random _random;
  final AudioBackend _backend = AudioBackend();
  bool _soundEnabled = true;
  bool _musicEnabled = true;

  /// The last music asked for, so turning it back on can resume it.
  Music? _music;

  GameAudio({Random? random}) : _random = random ?? Random();

  bool get isSoundEnabled => _soundEnabled;
  bool get isMusicEnabled => _musicEnabled;

  /// Never throws: the game runs silently if audio is unavailable. Effects
  /// requested before this completes are skipped.
  Future<void> preload() => _backend.preload(
        effects: [for (final sound in Sound.values) sound.file],
        music: [for (final track in Music.values) track.file],
      );

  /// Plays [sound], quieter with [volume] as a share of its own.
  void play(Sound sound, {double volume = 1}) {
    if (!_soundEnabled) {
      return;
    }

    _backend.playEffect(sound.file, sound.volume * volume);
  }

  /// One of a shot's [samples]: mostly the last, the main one, sometimes
  /// one of the others.
  void playShot(List<Sound> samples) {
    final roll = _random.nextInt(samples.length * 2);
    play(samples[min(roll, samples.length - 1)]);
  }

  void playMusic(Music track) {
    _music = track;
    if (!_musicEnabled) {
      return;
    }

    _backend.playMusic(track.file, track.volume);
  }

  void toggleSound() => _soundEnabled = !_soundEnabled;

  void toggleMusic() {
    _musicEnabled = !_musicEnabled;
    if (!_musicEnabled) {
      _backend.stopMusic();
      return;
    }

    final music = _music;
    if (music != null) {
      playMusic(music);
    }
  }
}
