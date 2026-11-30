// The game's sound in browsers, through one shared Web Audio context.
//
// The audio plugin made an AudioContext for every player it created and
// never closed one: sixteen at start for the effect pools, one more for
// each music track and for each burst of shots past a pool's size. Each
// context keeps its own audio thread running, which phones can't afford.
// Here one context plays everything: the effects are decoded once and each
// play is a throwaway buffer source; the music streams from one <audio>
// element routed through a gain node, as iPhones ignore an element's own
// volume. A browser without Web Audio stays silent.
//
// The Dart side (lib/audio/audio_backend_web.dart) talks to these:
//   swAudioLoad(name, url) -> Promise<void>
//   swAudioPlay(name, volume)
//   swAudioMusic(url, volume)   a null url stops the music
(function () {
  var AudioContextClass = window.AudioContext || window.webkitAudioContext;
  var context = AudioContextClass ? new AudioContextClass() : null;
  var buffers = {};

  var music = null;
  var musicGain = null;
  var musicUrl = null;

  function ignore() {}

  // Browsers let a page make sound only after a tap or a key, and iPhones
  // suspend the context again after a call or a trip to another app: each
  // gesture resumes it until it runs. iPhones start an element only from
  // inside the gesture itself, so the music doesn't wait for the resume:
  // routed into the context, it stays silent until that lands.
  function unlock() {
    if (context.state !== 'running') {
      Promise.resolve(context.resume()).catch(ignore);
    }
    if (music && musicUrl && music.paused) {
      Promise.resolve(music.play()).catch(ignore);
    }
  }

  if (context) {
    ['pointerup', 'touchend', 'click', 'keydown'].forEach(function (type) {
      window.addEventListener(type, unlock, true);
    });
  }

  // Before the first gesture the music waits for unlock() to start it.
  function startMusic() {
    if (musicUrl && music.paused && context.state === 'running') {
      Promise.resolve(music.play()).catch(ignore);
    }
  }

  function decode(data) {
    // Older Safari only takes callbacks.
    return new Promise(function (resolve, reject) {
      context.decodeAudioData(data, resolve, reject);
    });
  }

  window.swAudioLoad = function (name, url) {
    if (!context) {
      return Promise.resolve();
    }

    return fetch(url)
      .then(function (response) {
        if (!response.ok) {
          throw new Error('HTTP ' + response.status + ' for ' + url);
        }
        return response.arrayBuffer();
      })
      .then(decode)
      .then(function (buffer) { buffers[name] = buffer; });
  };

  // An effect asked for before the sound is unlocked is dropped rather than
  // queued, so a backlog doesn't go off at once with the first tap.
  window.swAudioPlay = function (name, volume) {
    var buffer = buffers[name];
    if (!buffer || context.state !== 'running') {
      return;
    }

    var source = context.createBufferSource();
    var gain = context.createGain();
    source.buffer = buffer;
    gain.gain.value = volume;
    source.connect(gain);
    gain.connect(context.destination);
    source.start();
  };

  window.swAudioMusic = function (url, volume) {
    if (!context) {
      return;
    }
    if (!music) {
      music = new Audio();
      music.loop = true;
      music.preload = 'auto';
      musicGain = context.createGain();
      context.createMediaElementSource(music).connect(musicGain);
      musicGain.connect(context.destination);
    }

    musicGain.gain.value = volume;
    if (url === musicUrl) {
      startMusic();
      return;
    }

    music.pause();
    musicUrl = url;
    if (url) {
      music.src = url;
      startMusic();
    } else {
      music.removeAttribute('src');
      music.load();
    }
  };
})();
