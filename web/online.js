// WebRTC glue for online games, without a signaling server: the codes the
// Dart side shows stand in for one. The host's invite goes to the guest by
// hand; the guest's answer comes back through the site's lobby
// (lobby.js), or by hand where there is none. The codes are the session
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

  // The local candidates come at once, the public address once a STUN
  // server answers, which can take seconds. A code without the public one
  // connects only within one network, so the wait is for it, or for the
  // gathering to end. A network that never answers STUN still gets a code
  // after the timeout, with what is there.
  var GATHER_TIMEOUT_MS = 5000;

  // A public address may have company (IPv6, another network interface):
  // a moment more takes them along.
  var AFTER_PUBLIC_MS = 300;

  var PUBLIC_CANDIDATE = / udp .* typ (srflx|relay)/i;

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
    var pc = peer.pc;
    return new Promise(function (resolve) {
      if (pc.iceGatheringState === 'complete') {
        resolve();
        return;
      }

      var timers = [];
      var finish = function () {
        timers.forEach(clearTimeout);
        pc.removeEventListener('icegatheringstatechange', onState);
        pc.removeEventListener('icecandidate', onCandidate);
        resolve();
      };
      var soon = function () {
        timers.push(setTimeout(finish, AFTER_PUBLIC_MS));
      };
      var onState = function () {
        if (pc.iceGatheringState === 'complete') {
          finish();
        }
      };
      var onCandidate = function (event) {
        if (event.candidate && PUBLIC_CANDIDATE.test(event.candidate.candidate)) {
          soon();
        }
      };
      pc.addEventListener('icegatheringstatechange', onState);
      pc.addEventListener('icecandidate', onCandidate);
      timers.push(setTimeout(finish, GATHER_TIMEOUT_MS));
      // The public address may have come before these listeners did.
      if (pc.localDescription && pc.localDescription.sdp.split('\n').some(function (line) {
        return line.indexOf('a=candidate:') === 0 && PUBLIC_CANDIDATE.test(line);
      })) {
        soon();
      }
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
