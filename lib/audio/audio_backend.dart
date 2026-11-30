import 'audio_backend_stub.dart'
    if (dart.library.js_util) 'audio_backend_web.dart';

/// Where the sound files really play: flame_audio's players in native
/// builds, one shared Web Audio context in browsers. Files are named as
/// under assets/audio/.
abstract class AudioBackend {
  factory AudioBackend() => createAudioBackend();

  /// Readies the [effects] to play at once. Never throws: without them the
  /// game runs silently.
  Future<void> preload(
      {required List<String> effects, required List<String> music});

  /// An effect asked for before it is ready is skipped.
  void playEffect(String file, double volume);

  /// Loops [file] in place of the music playing.
  void playMusic(String file, double volume);

  void stopMusic();
}
