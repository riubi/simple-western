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
// The effects go through a limiter, so a blast over a volley doesn't clip,
// and a sound plays only so many times at once, the oldest fading out for
// the newest: a shotgun's pellets glancing off one rock together ring once,
// not five times over. While the page is hidden the context sleeps and
// the music pauses, sparing a phone's battery.
//
// The Dart side (lib/audio/audio_backend_web.dart) talks to these:
//   swAudioLoad(name, url) -> Promise<void>
//   swAudioPlay(name, volume)
//   swAudioMusic(url, volume)   a null url stops the music
(function () {
  var AudioContextClass = window.AudioContext || window.webkitAudioContext;
  var context = AudioContextClass ? new AudioContextClass() : null;
  var buffers = {};

  // How many of one sound may play at once, and of all of them; how soon
  // after itself a sound may start again; how quickly one cut short fades.
  var MAX_PER_SOUND = 4;
  var MAX_VOICES = 24;
  var RETRIGGER_SECONDS = 0.03;
  var CUT_SECONDS = 0.04;
  var voices = [];
  var lastStart = {};

  // The sound a file is a take of: ricochet-3.mp3 is one of ricochet.mp3's.
  function soundOf(name) {
    return name.replace(/-\d+(\.\w+)$/, '$1');
  }

  // The effects' bus: a limiter catching the peaks of sounds piling up.
  var effects = null;
  if (context) {
    var limiter = context.createDynamicsCompressor();
    limiter.threshold.value = -6;
    limiter.knee.value = 6;
    limiter.ratio.value = 12;
    limiter.attack.value = 0.003;
    limiter.release.value = 0.15;
    limiter.connect(context.destination);
    effects = limiter;
  }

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
    document.addEventListener('visibilitychange', function () {
      if (document.hidden) {
        if (music) {
          music.pause();
        }
        Promise.resolve(context.suspend()).catch(ignore);
      } else {
        // Browsers that need a gesture for it wait for the next one.
        unlock();
      }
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
  // So is one following itself too closely to be told apart. Past the
  // voices a sound or the game may have going at once, the oldest fades out
  // for the new one.
  window.swAudioPlay = function (name, volume) {
    var buffer = buffers[name];
    if (!buffer || context.state !== 'running') {
      return;
    }
    var now = context.currentTime;
    var sound = soundOf(name);
    if (now - (lastStart[sound] || -1) < RETRIGGER_SECONDS) {
      return;
    }
    lastStart[sound] = now;

    var same = voices.filter(function (voice) { return voice.sound === sound; });
    if (same.length >= MAX_PER_SOUND) {
      cut(same[0], now);
    }
    if (voices.length >= MAX_VOICES) {
      cut(voices[0], now);
    }

    var source = context.createBufferSource();
    var gain = context.createGain();
    source.buffer = buffer;
    gain.gain.value = volume;
    source.connect(gain);
    gain.connect(effects);
    var voice = { sound: sound, source: source, gain: gain };
    voices.push(voice);
    source.onended = function () {
      var at = voices.indexOf(voice);
      if (at >= 0) {
        voices.splice(at, 1);
      }
      gain.disconnect();
    };
    source.start();
  };

  // Fades [voice] out quickly, without a click, and lets it go.
  function cut(voice, now) {
    var at = voices.indexOf(voice);
    if (at >= 0) {
      voices.splice(at, 1);
    }
    voice.gain.gain.setTargetAtTime(0, now, CUT_SECONDS / 4);
    voice.source.stop(now + CUT_SECONDS);
  }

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
