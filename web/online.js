// WebRTC glue for online duels, without any server: the two players swap
// the codes the Dart side shows them by hand. The codes are the session
// descriptions with the ICE candidates already gathered inside, so each
// side's code is complete and no trickle channel is needed.
//
// The Dart side (lib/online/) talks to these through dart:js_interop:
//   swOnlineHost(onOpen, onMessage, onClose) -> Promise<string> offer sdp
//   swOnlineJoin(offerSdp, onOpen, onMessage, onClose) -> Promise<string> answer sdp
//   swOnlineAccept(answerSdp) -> Promise<void>
//   swOnlineSend(text), swOnlineClose()
(function () {
  var pc = null;
  var dc = null;

  var ICE_SERVERS = [
    'stun:stun.l.google.com:19302',
    'stun:stun1.l.google.com:19302',
  ];

  // Gives the gathered candidates time to land in the SDP. A host on a
  // network that never answers STUN still gets a usable code: the wait
  // ends with what is there.
  var GATHER_TIMEOUT_MS = 8000;

  function wireChannel(onOpen, onMessage, onClose) {
    dc.onopen = function () { onOpen(); };
    dc.onmessage = function (event) { onMessage(String(event.data)); };
    dc.onclose = function () { onClose(); };
  }

  function makePeer(onOpen, onMessage, onClose) {
    pc = new RTCPeerConnection({ iceServers: [{ urls: ICE_SERVERS }] });
    pc.ondatachannel = function (event) {
      dc = event.channel;
      wireChannel(onOpen, onMessage, onClose);
    };
    pc.onconnectionstatechange = function () {
      if (pc.connectionState === 'failed' || pc.connectionState === 'closed') {
        onClose();
      }
    };
  }

  function waitForIceGathered() {
    return new Promise(function (resolve) {
      if (pc.iceGatheringState === 'complete') {
        resolve();
        return;
      }
      var timer = setTimeout(resolve, GATHER_TIMEOUT_MS);
      pc.addEventListener('icegatheringstatechange', function () {
        if (pc.iceGatheringState === 'complete') {
          clearTimeout(timer);
          resolve();
        }
      });
    });
  }

  window.swOnlineHost = function (onOpen, onMessage, onClose) {
    makePeer(onOpen, onMessage, onClose);
    dc = pc.createDataChannel('game');
    wireChannel(onOpen, onMessage, onClose);
    return pc.createOffer()
      .then(function (offer) { return pc.setLocalDescription(offer); })
      .then(waitForIceGathered)
      .then(function () { return pc.localDescription.sdp; });
  };

  window.swOnlineJoin = function (offerSdp, onOpen, onMessage, onClose) {
    makePeer(onOpen, onMessage, onClose);
    return pc.setRemoteDescription({ type: 'offer', sdp: offerSdp })
      .then(function () { return pc.createAnswer(); })
      .then(function (answer) { return pc.setLocalDescription(answer); })
      .then(waitForIceGathered)
      .then(function () { return pc.localDescription.sdp; });
  };

  window.swOnlineAccept = function (answerSdp) {
    return pc.setRemoteDescription({ type: 'answer', sdp: answerSdp });
  };

  window.swOnlineSend = function (text) {
    if (dc && dc.readyState === 'open') {
      dc.send(text);
    }
  };

  window.swOnlineClose = function () {
    if (dc) {
      dc.close();
      dc = null;
    }
    if (pc) {
      pc.close();
      pc = null;
    }
  };
})();
