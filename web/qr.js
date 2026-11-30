// Camera QR scanning for the online lobby, without any package: the native
// BarcodeDetector where the browser has one (Chrome, Edge, Android), the
// vendored jsQR elsewhere (Safari, Firefox). One found code stops the
// camera and goes to the callback.
//
// The Dart side (lib/online/qr_scan_web.dart) talks to these:
//   swQrAvailable() -> bool
//   swQrCreateVideo() -> the video element the platform view shows
//   swQrStart(onCode, onError)
//   swQrStop()
(function () {
  var video = null;
  var stream = null;
  var timer = 0;
  var jsqrLoad = null;

  // A start or a stop retires every pending async step of the runs before.
  var runId = 0;

  function stopTracks(media) {
    media.getTracks().forEach(function (track) { track.stop(); });
  }

  window.swQrAvailable = function () {
    return !!(window.isSecureContext && navigator.mediaDevices &&
      navigator.mediaDevices.getUserMedia);
  };

  window.swQrCreateVideo = function () {
    video = document.createElement('video');
    // Muted and inline, or iPhone Safari refuses to play the feed.
    video.muted = true;
    video.playsInline = true;
    video.style.width = '100%';
    video.style.height = '100%';
    video.style.objectFit = 'cover';
    return video;
  };

  window.swQrStart = function (onCode, onError) {
    window.swQrStop();
    var run = runId;
    var live = function () { return run === runId; };
    makeDecoder()
      .then(function (decode) {
        if (!live()) {
          return null;
        }
        return navigator.mediaDevices
          .getUserMedia({ video: { facingMode: 'environment' }, audio: false })
          .then(function (media) {
            // Stopped while the camera prompt was open: give the feed back.
            if (!live()) {
              stopTracks(media);
              return null;
            }
            stream = media;
            // The platform view builds in the same gesture the start came
            // from, so the element is there by now.
            video.srcObject = stream;
            return video.play().then(function () { return decode; });
          });
      })
      .then(function (decode) {
        if (decode && live()) {
          tick(decode, onCode, live);
        }
      })
      .catch(function (error) {
        if (!live()) {
          return;
        }
        window.swQrStop();
        onError(String(error && error.name ? error.name : error));
      });
  };

  window.swQrStop = function () {
    runId++;
    if (timer) {
      clearTimeout(timer);
      timer = 0;
    }
    if (stream) {
      stopTracks(stream);
      stream = null;
    }
  };

  function makeDecoder() {
    if ('BarcodeDetector' in window) {
      var detector = new BarcodeDetector({ formats: ['qr_code'] });
      return Promise.resolve(function () {
        return detector.detect(video).then(function (codes) {
          return codes.length ? codes[0].rawValue : null;
        });
      });
    }
    return loadJsQr().then(function () {
      var canvas = document.createElement('canvas');
      var context = canvas.getContext('2d', { willReadFrequently: true });
      return function () {
        canvas.width = video.videoWidth;
        canvas.height = video.videoHeight;
        context.drawImage(video, 0, 0);
        var image = context.getImageData(0, 0, canvas.width, canvas.height);
        var found = window.jsQR(image.data, image.width, image.height);
        return Promise.resolve(found ? found.data : null);
      };
    });
  }

  function loadJsQr() {
    if (window.jsQR) {
      return Promise.resolve();
    }
    if (!jsqrLoad) {
      jsqrLoad = new Promise(function (resolve, reject) {
        var script = document.createElement('script');
        script.src = 'vendor/jsQR.js';
        script.onload = resolve;
        script.onerror = function () { reject(new Error('jsQR failed to load')); };
        document.head.appendChild(script);
      });
    }
    return jsqrLoad;
  }

  function tick(decode, onCode, live) {
    if (!stream || !live()) {
      return;
    }
    decode().then(function (code) {
      if (!stream || !live()) {
        return;
      }
      if (code) {
        window.swQrStop();
        onCode(code);
        return;
      }
      timer = setTimeout(function () { tick(decode, onCode, live); }, 200);
    }, function () {
      if (stream && live()) {
        timer = setTimeout(function () { tick(decode, onCode, live); }, 500);
      }
    });
  }
})();
