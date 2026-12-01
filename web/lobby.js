// The browser's side of lobby.php. What travels through the site is sealed
// here with AES-GCM under keys only the two browsers have:
//
// - A mailbox: the invite carries a secret, both ends make the mailbox id
//   and the key from it, and the guest's answer waits there for the host.
// - A room: its listing carries the host's ECDH key; a guest makes a fresh
//   key of its own for each try, and both ends make the same two secrets
//   from the pair, one each way. The guest's messages go to the room's
//   queue with its key in front; the host's replies go to the guest's
//   mailbox under the other secret.
//
// Where the site doesn't run the lobby, or the page has no WebCrypto (plain
// http away from localhost), these fail, and the players swap codes by hand.
//
// The Dart side (lib/online/lobby_web.dart) talks to these; secrets are
// base64url:
//   swLobbySend(secret, text) -> Promise<void>
//   swLobbyWatch(secret, onText) -> handle;   swLobbyUnwatch(handle)
//   swRoomOpen(fields, onMessage(guest, text, replySecret), onGone)
//     -> Promise<string> room id; fields: JSON {p, mode, players, capacity}
//   swRoomUpdate(room, fields), swRoomClose(room)
//   swRoomList(protocol) -> Promise<string> JSON list of the open rooms
//   swRoomJoin(room, hostKey) -> Promise<string> JSON {guest, toHost, toGuest}
//   swRoomSend(room, guest, toHost, text) -> Promise<string> 'sent', 'gone'
//     for a room that went, 'busy' for one that takes no more for now
(function () {
  var ENDPOINT = new URL('lobby.php', document.baseURI).href;

  var ROOM_ID = /^[0-9a-f]{16}$/;
  var TOKEN = /^[0-9a-f]{32}$/;
  var PUBLIC_KEY = /^[A-Za-z0-9_-]{87}$/;
  var IV_BYTES = 12;
  var CURVE = { name: 'ECDH', namedCurve: 'P-256' };

  // The site holds a poll until a message comes or it gives up; a poll back
  // sooner than this waits out the rest, and trouble gets some rest.
  var MIN_POLL_MS = 1000;
  var RETRY_MS = [1000, 2000, 5000, 10000];

  var encoder = new TextEncoder();
  var decoder = new TextDecoder();

  function subtle() {
    var crypto = window.crypto && window.crypto.subtle;
    if (!crypto) {
      throw new Error('No WebCrypto on this page');
    }
    return crypto;
  }

  function fromBase64Url(text) {
    var base64 = text.replace(/-/g, '+').replace(/_/g, '/').replace(/=+$/, '');
    while (base64.length % 4) {
      base64 += '=';
    }
    var binary = atob(base64);
    var bytes = new Uint8Array(binary.length);
    for (var i = 0; i < binary.length; i++) {
      bytes[i] = binary.charCodeAt(i);
    }
    return bytes;
  }

  function toBase64Url(bytes) {
    var binary = '';
    for (var i = 0; i < bytes.length; i++) {
      binary += String.fromCharCode(bytes[i]);
    }
    return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  }

  function hkdf(info, salt) {
    return { name: 'HKDF', hash: 'SHA-256', salt: salt || new Uint8Array(0), info: encoder.encode(info) };
  }

  // A mailbox: its id and its sealing key, both from the secret. The id is
  // the key's associated data too, so a message holds only in its mailbox.
  function mailbox(secret) {
    return Promise.resolve().then(function () {
      return subtle().importKey('raw', fromBase64Url(secret), 'HKDF', false, ['deriveBits', 'deriveKey']);
    }).then(function (master) {
      return Promise.all([
        subtle().deriveBits(hkdf('sw-mailbox-id'), master, 128),
        subtle().deriveKey(hkdf('sw-mailbox-key'), master, { name: 'AES-GCM', length: 256 }, false,
          ['encrypt', 'decrypt']),
      ]);
    }).then(function (made) {
      var id = Array.prototype.map.call(new Uint8Array(made[0]), function (byte) {
        return ('0' + byte.toString(16)).slice(-2);
      }).join('');
      return { id: id, key: made[1], aad: encoder.encode(id) };
    });
  }

  function seal(secret, text) {
    return mailbox(secret).then(function (box) {
      var iv = window.crypto.getRandomValues(new Uint8Array(IV_BYTES));
      return subtle().encrypt({ name: 'AES-GCM', iv: iv, additionalData: box.aad }, box.key, encoder.encode(text))
        .then(function (sealed) {
          var message = new Uint8Array(IV_BYTES + sealed.byteLength);
          message.set(iv);
          message.set(new Uint8Array(sealed), IV_BYTES);
          return toBase64Url(message);
        });
    });
  }

  function unseal(secret, message) {
    return mailbox(secret).then(function (box) {
      var bytes = fromBase64Url(message);
      return subtle().decrypt({ name: 'AES-GCM', iv: bytes.subarray(0, IV_BYTES), additionalData: box.aad },
        box.key, bytes.subarray(IV_BYTES));
    }).then(function (plain) { return decoder.decode(plain); });
  }

  function post(fields, keepalive) {
    return fetch(ENDPOINT, {
      method: 'POST',
      body: new URLSearchParams(fields),
      cache: 'no-store',
      keepalive: !!keepalive,
    });
  }

  // The polls going on, so a page back from the background can poll at once.
  var watches = {};
  var nextHandle = 1;

  // Long-polls one queue, mailbox or room ({box} or {room, token}), handing
  // each new message to onMessage; a queue that is gone, or a site with no
  // lobby, ends it with onGone.
  function watch(target, onMessage, onGone) {
    var handle = nextHandle++;
    var state = { stopped: false, after: 0, failures: 0, controller: null, timer: null, wake: null };
    watches[handle] = state;

    function outcome(response) {
      if (response.status === 204) {
        return 'again';
      }
      if (response.status >= 500) {
        return 'retry';
      }
      if (response.status !== 200) {
        return 'gone';
      }
      return response.json().then(function (reply) {
        var items = reply && Array.isArray(reply.q) ? reply.q : [];
        // One after the other, so a knock is in before its answer.
        return items.reduce(function (done, item) {
          return done.then(function () {
            if (state.stopped || typeof item.n !== 'number' || typeof item.m !== 'string') {
              return;
            }
            state.after = Math.max(state.after, item.n);
            return onMessage(item.m);
          });
        }, Promise.resolve()).then(function () { return 'again'; });
      }, function () { return 'gone'; });
    }

    function poll() {
      if (state.stopped) {
        return;
      }
      var started = Date.now();
      var fields = { action: 'wait', after: state.after };
      Object.keys(target).forEach(function (name) { fields[name] = target[name]; });
      state.controller = new AbortController();
      fetch(ENDPOINT, {
        method: 'POST',
        body: new URLSearchParams(fields),
        cache: 'no-store',
        signal: state.controller.signal,
      })
        .then(outcome, function () { return 'retry'; })
        .then(function (next) {
          if (state.stopped) {
            return;
          }
          if (next === 'gone') {
            unwatch(handle);
            onGone();
            return;
          }
          var wait;
          if (next === 'again') {
            state.failures = 0;
            wait = Math.max(0, MIN_POLL_MS - (Date.now() - started));
          } else {
            wait = RETRY_MS[Math.min(state.failures++, RETRY_MS.length - 1)];
          }
          // A page in the background gets its timers held back, so the next
          // poll, which also keeps a room listed, goes at once where it may.
          if (wait === 0) {
            poll();
            return;
          }
          state.wake = poll;
          state.timer = setTimeout(function () {
            state.wake = null;
            poll();
          }, wait);
        });
    }

    poll();
    return handle;
  }

  // Ends the poll in flight too: each holds a worker on the site.
  function unwatch(handle) {
    var state = watches[handle];
    if (!state) {
      return;
    }
    delete watches[handle];
    state.stopped = true;
    clearTimeout(state.timer);
    if (state.controller) {
      state.controller.abort();
    }
  }

  document.addEventListener('visibilitychange', function () {
    if (document.visibilityState !== 'visible') {
      return;
    }
    Object.keys(watches).forEach(function (handle) {
      var state = watches[handle];
      if (state.wake) {
        clearTimeout(state.timer);
        var wake = state.wake;
        state.wake = null;
        wake();
      }
    });
  });

  window.swLobbySend = function (secret, text) {
    return Promise.all([mailbox(secret), seal(secret, text)])
      .then(function (made) {
        return post({ action: 'send', box: made[0].id, m: made[1] });
      })
      .then(function (response) {
        // Anything else, a page of the site's or the script's own text where
        // PHP doesn't run, is no lobby.
        if (response.status !== 204) {
          throw new Error('The lobby answered ' + response.status);
        }
      });
  };

  // The handles the Dart side holds, for the polls that start once the
  // mailbox id is made.
  var mailboxWatches = {};

  window.swLobbyWatch = function (secret, onText) {
    var handle = nextHandle++;
    mailboxWatches[handle] = null;
    mailbox(secret).then(function (box) {
      if (!(handle in mailboxWatches)) {
        return;
      }
      mailboxWatches[handle] = watch({ box: box.id }, function (message) {
        return unseal(secret, message).then(onText, function () {
          // Sealed with another key: nothing for this mailbox.
        });
      }, function () {
        console.warn('No lobby on this site: the answers go by hand.');
      });
    }, function (error) {
      console.warn('No lobby: ' + error.message);
    });
    return handle;
  };

  window.swLobbyUnwatch = function (handle) {
    if (mailboxWatches[handle]) {
      unwatch(mailboxWatches[handle]);
    }
    delete mailboxWatches[handle];
  };

  function newKeys() {
    return Promise.resolve().then(function () {
      return subtle().generateKey(CURVE, false, ['deriveBits']);
    }).then(function (pair) {
      return subtle().exportKey('raw', pair.publicKey).then(function (raw) {
        return { privateKey: pair.privateKey, key: toBase64Url(new Uint8Array(raw)) };
      });
    });
  }

  // The two secrets of a guest's try, the same on both ends, bound to the
  // room and both keys: one for what goes to the host, one for its replies.
  function roomSecrets(privateKey, theirKey, room, hostKey, guestKey) {
    return subtle().importKey('raw', fromBase64Url(theirKey), CURVE, false, [])
      .then(function (publicKey) {
        return subtle().deriveBits({ name: 'ECDH', public: publicKey }, privateKey, 256);
      })
      .then(function (shared) {
        return subtle().importKey('raw', shared, 'HKDF', false, ['deriveBits']);
      })
      .then(function (master) {
        var salt = encoder.encode(room + '.' + hostKey + '.' + guestKey);
        function secret(info) {
          return subtle().deriveBits(hkdf(info, salt), master, 128)
            .then(function (bits) { return toBase64Url(new Uint8Array(bits)); });
        }
        return Promise.all([secret('sw-room-to-host'), secret('sw-room-to-guest')]);
      })
      .then(function (made) { return { toHost: made[0], toGuest: made[1] }; });
  }

  function roomFields(fieldsJson) {
    var fields = JSON.parse(fieldsJson);
    return { p: fields.p, mode: fields.mode, players: fields.players, capacity: fields.capacity };
  }

  // The host's open rooms, by id.
  var rooms = {};

  window.swRoomOpen = function (fieldsJson, onMessage, onGone) {
    var fields = roomFields(fieldsJson);
    return newKeys().then(function (keys) {
      fields.action = 'open';
      fields.key = keys.key;
      return post(fields)
        .then(function (response) {
          if (response.status !== 200) {
            throw new Error('The lobby answered ' + response.status);
          }
          return response.json();
        })
        .then(function (reply) {
          if (!reply || !ROOM_ID.test(reply.room) || !TOKEN.test(reply.token)) {
            throw new Error('No room in the reply');
          }
          var room = { id: reply.room, token: reply.token, guests: {} };
          rooms[room.id] = room;
          room.watch = watch({ room: room.id, token: room.token }, function (message) {
            var dot = message.indexOf('.');
            var guest = message.slice(0, dot);
            if (!PUBLIC_KEY.test(guest)) {
              return;
            }
            if (!room.guests[guest]) {
              room.guests[guest] = roomSecrets(keys.privateKey, guest, room.id, keys.key, guest);
            }
            var secrets;
            return room.guests[guest]
              .then(function (made) {
                secrets = made;
                return unseal(secrets.toHost, message.slice(dot + 1));
              })
              .then(function (text) {
                if (rooms[room.id]) {
                  onMessage(guest, text, secrets.toGuest);
                }
              }, function () {
                // Sealed with another key: nobody's of this room.
              });
          }, function () {
            delete rooms[room.id];
            onGone();
          });
          return room.id;
        });
    });
  };

  window.swRoomUpdate = function (id, fieldsJson) {
    var room = rooms[id];
    if (room) {
      var fields = roomFields(fieldsJson);
      fields.action = 'update';
      fields.room = id;
      fields.token = room.token;
      post(fields).catch(function () {});
    }
  };

  function closeRoom(room, keepalive) {
    delete rooms[room.id];
    unwatch(room.watch);
    post({ action: 'close', room: room.id, token: room.token }, keepalive).catch(function () {});
  }

  window.swRoomClose = function (id) {
    if (rooms[id]) {
      closeRoom(rooms[id], false);
    }
  };

  // A closed page takes its rooms off the list at once.
  window.addEventListener('pagehide', function () {
    Object.keys(rooms).forEach(function (id) { closeRoom(rooms[id], true); });
  });

  window.swRoomList = function (protocol) {
    return fetch(ENDPOINT + '?rooms=' + encodeURIComponent(protocol), { cache: 'no-store' })
      .then(function (response) {
        if (response.status !== 200) {
          throw new Error('The lobby answered ' + response.status);
        }
        return response.json();
      })
      .then(function (reply) {
        if (!reply || !Array.isArray(reply.rooms)) {
          throw new Error('No room list in the reply');
        }
        return JSON.stringify(reply.rooms);
      });
  };

  // A fresh key for every try: a second one after a wrong code shares
  // nothing with the first.
  window.swRoomJoin = function (id, hostKey) {
    if (!ROOM_ID.test(id) || !PUBLIC_KEY.test(hostKey)) {
      return Promise.reject(new Error('Not a room'));
    }
    return newKeys().then(function (keys) {
      return roomSecrets(keys.privateKey, hostKey, id, hostKey, keys.key).then(function (secrets) {
        return JSON.stringify({ guest: keys.key, toHost: secrets.toHost, toGuest: secrets.toGuest });
      });
    });
  };

  window.swRoomSend = function (id, guest, toHost, text) {
    return seal(toHost, text)
      .then(function (sealed) {
        return post({ action: 'send', room: id, m: guest + '.' + sealed });
      })
      .then(function (response) {
        if (response.status === 204) {
          return 'sent';
        }
        if (response.status === 404) {
          return 'gone';
        }
        if (response.status === 429) {
          return 'busy';
        }
        throw new Error('The lobby answered ' + response.status);
      });
  };
})();
