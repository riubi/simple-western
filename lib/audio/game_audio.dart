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
  explosion('explosion.mp3', .9),
  ricochet('ricochet.mp3', .25, takes: 10),
  glass('glass.mp3', .6),
  whistle('whistle.mp3', .7),
  piano('piano.mp3', .45, takes: 4);

  const Sound(this.file, this.volume, {this.takes = 1});

  final String file;
  final double volume;

  /// How many takes of the sound there are, one picked at random each time
  /// it plays: with more than one, [file] numbered from 1, as
  /// ricochet-1.mp3.
  final int takes;

  /// The files of the sound's takes.
  List<String> get files => takes == 1
      ? [file]
      : [for (var i = 1; i <= takes; i++) file.replaceFirst('.mp3', '-$i.mp3')];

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
        effects: [for (final sound in Sound.values) ...sound.files],
        music: [for (final track in Music.values) track.file],
      );

  /// Plays [sound], one of its takes, quieter with [volume] as a share of
  /// its own.
  void play(Sound sound, {double volume = 1}) {
    if (!_soundEnabled) {
      return;
    }

    final file = sound.takes == 1
        ? sound.file
        : sound.file
            .replaceFirst('.mp3', '-${_random.nextInt(sound.takes) + 1}.mp3');
    _backend.playEffect(file, sound.volume * volume);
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
