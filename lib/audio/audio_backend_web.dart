import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';

import 'audio_backend.dart';

@JS('swAudioLoad')
external JSPromise<JSAny?> _jsLoad(JSString name, JSString url);

@JS('swAudioPlay')
external void _jsPlay(JSString name, JSNumber volume);

@JS('swAudioMusic')
external void _jsMusic(JSString? url, JSNumber volume);

AudioBackend createAudioBackend() => _WebAudioBackend();

/// Talks to web/audio.js, which plays everything through one AudioContext.
/// The audio plugin's web players open a context each and never close it,
/// which phones can't afford.
class _WebAudioBackend implements AudioBackend {
  /// The music streams when it plays, so only the effects are loaded.
  @override
  Future<void> preload(
          {required List<String> effects, required List<String> music}) =>
      Future.wait([for (final file in effects) _load(file)]);

  @override
  void playEffect(String file, double volume) =>
      _jsPlay(file.toJS, volume.toJS);

  @override
  void playMusic(String file, double volume) =>
      _jsMusic(_url(file).toJS, volume.toJS);

  @override
  void stopMusic() => _jsMusic(null, 0.toJS);

  Future<void> _load(String file) async {
    try {
      await _jsLoad(file.toJS, _url(file).toJS).toDart;
    } catch (error) {
      debugPrint('Could not load $file: $error');
    }
  }

  /// Where the page serves an audio file, past its base href.
  static String _url(String file) =>
      ui_web.assetManager.getAssetUrl('assets/audio/$file');
}
