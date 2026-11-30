// WebRTC glue for online games, without any server: the players swap the
// codes the Dart side shows them by hand. The codes are the session
// descriptions with the ICE candidates already gathered inside, so each
// side's code is complete and no trickle channel is needed.
//
// The star's centre is the host: it keeps one connection per guest, and
// each guest keeps its single one to the host. The Dart side relays the
// guests' messages through the host.
//
// The Dart side (lib/online/) talks to these through dart:js_interop:
//   swOnlineHost(peerId, onOpen, onMessage, onClose) -> Promise<string> offer sdp
//   swOnlineJoin(offerSdp, onOpen, onMessage, onClose) -> Promise<string> answer sdp
//   swOnlineAccept(peerId, answerSdp) -> Promise<void>
//   swOnlineSend(peerId, text)
//   swOnlineClosePeer(peerId), swOnlineClose()
(function () {
  var peers = {};

  // The guest's one connection goes to the host.
  var HOST_ID = 'h';

  var ICE_SERVERS = [
    'stun:stun.l.google.com:19302',
    'stun:stun1.l.google.com:19302',
  ];

  // Gives the gathered candidates time to land in the SDP. A host on a
  // network that never answers STUN still gets a usable code: the wait
  // ends with what is there. Kept short — the code shows only after it.
  var GATHER_TIMEOUT_MS = 2500;

  function wireChannel(peer, onOpen, onMessage, onClose) {
    peer.dc.onopen = function () { onOpen(); };
    peer.dc.onmessage = function (event) { onMessage(String(event.data)); };
    peer.dc.onclose = function () { onClose(); };
  }

  function makePeer(id, onOpen, onMessage, onClose) {
    // A retry after a failed join reuses the id: the stale connection goes.
    if (peers[id]) {
      window.swOnlineClosePeer(id);
    }
    var peer = { pc: new RTCPeerConnection({ iceServers: [{ urls: ICE_SERVERS }] }), dc: null };
    peers[id] = peer;
    peer.pc.ondatachannel = function (event) {
      peer.dc = event.channel;
      wireChannel(peer, onOpen, onMessage, onClose);
    };
    peer.pc.onconnectionstatechange = function () {
      if (peer.pc.connectionState === 'failed' || peer.pc.connectionState === 'closed') {
        onClose();
      }
    };
    return peer;
  }

  function waitForIceGathered(peer) {
    return new Promise(function (resolve) {
      var finish = function (listener) {
        if (listener) {
          peer.pc.removeEventListener('icegatheringstatechange', listener);
        }
        clearTimeout(timer);
        resolve();
      };
      var timer = setTimeout(function () { finish(onGathered); }, GATHER_TIMEOUT_MS);
      var onGathered = function () {
        if (peer.pc.iceGatheringState === 'complete') {
          finish(onGathered);
        }
      };
      if (peer.pc.iceGatheringState === 'complete') {
        finish(null);
        return;
      }
      peer.pc.addEventListener('icegatheringstatechange', onGathered);
    });
  }

  window.swOnlineHost = function (id, onOpen, onMessage, onClose) {
    var peer = makePeer(id, onOpen, onMessage, onClose);
    peer.dc = peer.pc.createDataChannel('game');
    wireChannel(peer, onOpen, onMessage, onClose);
    return peer.pc.createOffer()
      .then(function (offer) { return peer.pc.setLocalDescription(offer); })
      .then(function () { return waitForIceGathered(peer); })
      .then(function () { return peer.pc.localDescription.sdp; });
  };

  window.swOnlineJoin = function (offerSdp, onOpen, onMessage, onClose) {
    var peer = makePeer(HOST_ID, onOpen, onMessage, onClose);
    return peer.pc.setRemoteDescription({ type: 'offer', sdp: offerSdp })
      .then(function () { return peer.pc.createAnswer(); })
      .then(function (answer) { return peer.pc.setLocalDescription(answer); })
      .then(function () { return waitForIceGathered(peer); })
      .then(function () { return peer.pc.localDescription.sdp; });
  };

  window.swOnlineAccept = function (id, answerSdp) {
    var peer = peers[id];
    if (!peer) {
      return Promise.reject(new Error('no invite for ' + id));
    }
    // A repeated accept, a double press for one, is not an error: the
    // answer is in already.
    if (peer.pc.signalingState === 'stable') {
      return Promise.resolve();
    }
    return peer.pc.setRemoteDescription({ type: 'answer', sdp: answerSdp });
  };

  window.swOnlineSend = function (id, text) {
    var peer = peers[id];
    if (peer && peer.dc && peer.dc.readyState === 'open') {
      peer.dc.send(text);
    }
  };

  window.swOnlineClosePeer = function (id) {
    var peer = peers[id];
    if (peer) {
      delete peers[id];
      if (peer.dc) {
        peer.dc.close();
      }
      peer.pc.close();
    }
  };

  window.swOnlineClose = function () {
    for (var id in peers) {
      window.swOnlineClosePeer(id);
    }
  };
})();
