<?php
// The online lobby's one service on the game's own site (web/lobby.js talks
// to it). Everything it holds waits in queues, for minutes:
//
// - A mailbox: a queue under an id the browsers make from a secret the
//   invite carries. A guest's answer to an invite link, and a host's reply
//   to a knock, wait in one, sealed with a key from the same secret.
// - A room: a host's listing (mode, seats, public key) and its queue, where
//   the guests' knocks and answers wait for the host, sealed to it. Only the
//   host, with its token, reads the queue; its wait keeps the room listed.
//
// Nothing comes here in the clear but the listings: no code, no answer. A
// room's code is checked by its host's browser; what bounds guessing it is
// how many messages a queue takes in a while.
//
//   GET  lobby.php                      -> {"lobby":1}: the site runs it
//   GET  lobby.php?rooms=P              -> {"rooms":[{id,mode,players,capacity,key}]}
//                                          of protocol P
//   POST action=send box|room m         -> 204; 404 for a room that is gone
//   POST action=wait box|room(+token) after
//                                       -> {"q":[{n,m}]}, what came after
//                                          `after`, or 204 after a while
//   POST action=open p mode players capacity key -> {"room","token"}
//   POST action=update room token mode players capacity -> 204
//   POST action=close room token        -> 204
//
// The POSTs are form-encoded, so the token stays out of addresses and the
// logs that keep them. Written for PHP 7.1 and up.

const BOX_ID = '/^[0-9a-f]{32}$/D';
const ROOM_ID = '/^[0-9a-f]{16}$/D';
const TOKEN = '/^[0-9a-f]{32}$/D';
// A P-256 public key, uncompressed, in base64url.
const PUBLIC_KEY = '/^[A-Za-z0-9_-]{87}$/D';
// Sealed text in base64url; a room's carries the guest's key before a dot.
const MESSAGE = '/^[A-Za-z0-9_.-]{1,2200}$/D';
const NUMBER = '/^[0-9]{1,9}$/D';
const MODES = ['duel', 'survival'];
const MAX_SEATS = 16;

// A mailbox outlives its invite: an answer comes within minutes or never.
const BOX_TTL_SECONDS = 600;
// A host's page may sleep a while in the background, as when it went to a
// messenger to send the code: its room waits that long for it.
const ROOM_TTL_SECONDS = 180;
const MAX_BOXES = 2000;
// A host makes a mailbox for every reply to a knock, a guest one for its
// answer to an invite.
const MAX_NEW_BOXES_PER_CLIENT = 200;
const MAX_ROOMS = 200;
const MAX_ROOMS_PER_CLIENT = 4;
const LISTED_ROOMS = 50;

// What a queue takes in a while, from anyone and from one client.
const WINDOW_SECONDS = 600;
const MAX_MESSAGES = 40;
const MAX_MESSAGES_PER_CLIENT = 12;

// Every waiting host holds a PHP worker for a poll; well under the front
// server's timeouts.
const POLL_SECONDS = 20;
const POLL_STEP_MICROSECONDS = 250000;
// How many polls may wait at once; the rest look once and come back, so a
// site short of workers still works, only with more requests.
const MAX_WAITS = 16;

// Every stored file is a .php file that ends any request for it before its
// content: the front server may hand out other files below the site by
// itself, but these go to PHP.
const GUARD = "<?php http_response_code(404); exit; ?>\n";

// A warning printed into a reply would turn it into no lobby at all for the
// browsers.
ini_set('display_errors', '0');
header('Cache-Control: no-store');
header('X-Content-Type-Options: nosniff');

function reply(int $status, $body = null)
{
    http_response_code($status);
    if ($body !== null) {
        header('Content-Type: application/json');
        echo json_encode($body, JSON_HEX_TAG | JSON_HEX_AMP | JSON_UNESCAPED_SLASHES);
    }
    exit;
}

/**
 * A folder of the site's own, or one in the temp folder where the site's
 * can't be written. Where the process can tell who it runs as, a folder of
 * anyone else's, as one another site made first in a shared temp folder, is
 * not used.
 */
function folder(): string
{
    static $folder = null;
    if ($folder !== null) {
        return $folder;
    }
    $owner = function_exists('posix_geteuid') ? posix_geteuid() : null;
    // The temp folder is shared: only one this process can tell is its own,
    // and nobody else's to open, is used.
    $candidates = [__DIR__ . '/lobby-data' => false, sys_get_temp_dir() . '/sw-lobby-' . md5(__DIR__) => true];
    foreach ($candidates as $candidate => $shared) {
        if ($shared && $owner === null) {
            continue;
        }
        if (!is_dir($candidate) && !@mkdir($candidate, 0700, true)) {
            continue;
        }
        if (is_link($candidate) || !is_writable($candidate)
            || ($owner !== null && @fileowner($candidate) !== $owner)
            || ($shared && (@fileperms($candidate) & 0077) !== 0)) {
            continue;
        }
        // No listing of the ids, where the servers would show one.
        if (!is_file("$candidate/index.html")) {
            @file_put_contents("$candidate/index.html", '');
            @file_put_contents("$candidate/.htaccess", "Options -Indexes\nRequire all denied\n");
        }
        return $folder = $candidate;
    }
    reply(503);
}

/** A GET's field from the address, a POST's from the body alone. */
function field(string $name, string $pattern): string
{
    $fields = ($_SERVER['REQUEST_METHOD'] ?? '') === 'POST' ? $_POST : $_GET;
    $value = $fields[$name] ?? null;
    if (!is_string($value) || !preg_match($pattern, $value)) {
        reply(400);
    }
    return $value;
}

function number_field(string $name, int $min, int $max): int
{
    $value = (int) field($name, NUMBER);
    if ($value < $min || $value > $max) {
        reply(400);
    }
    return $value;
}

/** A room's listing: the mode and the seats. */
function seat_fields(): array
{
    $mode = $_POST['mode'] ?? null;
    if (!is_string($mode) || !in_array($mode, MODES, true)) {
        reply(400);
    }
    $capacity = number_field('capacity', 1, MAX_SEATS);
    return ['mode' => $mode, 'capacity' => $capacity, 'players' => number_field('players', 0, $capacity)];
}

/** The queue asked for: [kind, id], a mailbox or a room. */
function target(): array
{
    if (isset($_POST['room'])) {
        return ['room', field('room', ROOM_ID)];
    }
    return ['box', field('box', BOX_ID)];
}

/**
 * Who asks, as far as the caps go: a keyed hash of the address, so the files
 * hold no addresses. Behind the site's own front server every request comes
 * from it, so there the address it forwards counts.
 */
function client(): string
{
    $address = $_SERVER['REMOTE_ADDR'] ?? '';
    if (filter_var($address, FILTER_VALIDATE_IP, FILTER_FLAG_NO_PRIV_RANGE | FILTER_FLAG_NO_RES_RANGE) === false) {
        $forwarded = $_SERVER['HTTP_X_REAL_IP'] ?? '';
        if ($forwarded === '' && isset($_SERVER['HTTP_X_FORWARDED_FOR'])) {
            $hops = explode(',', (string) $_SERVER['HTTP_X_FORWARDED_FOR']);
            $forwarded = trim(end($hops));
        }
        if (filter_var($forwarded, FILTER_VALIDATE_IP) !== false) {
            $address = $forwarded;
        }
    }
    $salt = read_guarded(folder() . '/salt.php');
    if ($salt === null || !preg_match('/^[0-9a-f]{64}$/D', $salt)) {
        $salt = bin2hex(random_bytes(32));
        write_guarded(folder() . '/salt.php', $salt);
    }
    return substr(hash_hmac('sha256', $address, $salt), 0, 32);
}

function read_guarded(string $path)
{
    clearstatcache(true, $path);
    $content = is_file($path) ? @file_get_contents($path) : false;
    if ($content === false || strncmp($content, GUARD, strlen(GUARD)) !== 0) {
        return null;
    }
    return substr($content, strlen(GUARD));
}

/** Written aside and moved in, so a reader never sees half of it. */
function write_guarded(string $path, string $content)
{
    $temporary = folder() . '/tmp-' . bin2hex(random_bytes(8)) . '.php';
    if (file_put_contents($temporary, GUARD . $content) === false || !rename($temporary, $path)) {
        @unlink($temporary);
        reply(500);
    }
}

function path(string $kind, string $id): string
{
    return folder() . "/$kind-$id.php";
}

/** The mailbox or room, or null for one that is not there or is stale. */
function load(string $kind, string $id)
{
    $content = read_guarded(path($kind, $id));
    $record = $content === null ? null : json_decode($content, true);
    if (!is_array($record)) {
        return null;
    }
    $ttl = $kind === 'room' ? ROOM_TTL_SECONDS : BOX_TTL_SECONDS;
    return $record['seen'] >= time() - $ttl ? $record : null;
}

function save(string $kind, string $id, array $record)
{
    $json = json_encode($record, JSON_HEX_TAG | JSON_HEX_AMP | JSON_HEX_APOS | JSON_HEX_QUOT);
    if ($json === false) {
        reply(500);
    }
    write_guarded(path($kind, $id), $json);
}

/**
 * Runs [change] holding the one lock every write takes, so writers don't
 * undo each other. A waiting poll never holds it.
 */
function locked(callable $change)
{
    $lock = fopen(folder() . '/lock.php', 'c');
    if ($lock === false || !flock($lock, LOCK_EX)) {
        reply(503);
    }
    if (fstat($lock)['size'] === 0) {
        fwrite($lock, GUARD);
    }
    try {
        return $change();
    } finally {
        flock($lock, LOCK_UN);
        fclose($lock);
    }
}

/** The live rooms, as [id => room]. */
function rooms(): array
{
    $rooms = [];
    foreach (glob(folder() . '/room-*.php') ?: [] as $file) {
        if (preg_match('/^room-([0-9a-f]{16})$/D', basename($file, '.php'), $parts)
            && ($room = load('room', $parts[1])) !== null) {
            $rooms[$parts[1]] = $room;
        }
    }
    return $rooms;
}

/** Drops what went stale; the live rooms, as [id => room]. Under the lock. */
function sweep(): array
{
    clearstatcache();
    foreach (glob(folder() . '/*.php') ?: [] as $file) {
        $name = basename($file, '.php');
        // A mailbox's file changes with every message, the only time it is
        // seen, so its age tells without reading it. A room's doesn't: a
        // guest's message leaves it as old as its host's last wait.
        if (preg_match('/^room-([0-9a-f]{16})$/D', $name, $parts)) {
            if (load('room', $parts[1]) === null) {
                @unlink($file);
            }
        } elseif (preg_match('/^(box|tmp)-/', $name, $parts)) {
            if (@filemtime($file) < time() - ($parts[1] === 'box' ? BOX_TTL_SECONDS : 60)) {
                @unlink($file);
            }
        }
    }
    return rooms();
}

function box_count(): int
{
    return count(glob(folder() . '/box-*.php') ?: []);
}

/** Counts a new mailbox against its client's share, or ends the reply. Under the lock. */
function count_new_box(string $client)
{
    $path = folder() . '/quota.php';
    $quota = json_decode((string) read_guarded($path), true);
    $since = time() - WINDOW_SECONDS;
    $fresh = [];
    foreach (is_array($quota) ? $quota : [] as $who => $times) {
        $times = array_values(array_filter((array) $times, function ($at) use ($since) {
            return is_int($at) && $at >= $since;
        }));
        if ($times) {
            $fresh[(string) $who] = $times;
        }
    }
    if (count($fresh[$client] ?? []) >= MAX_NEW_BOXES_PER_CLIENT) {
        reply(429);
    }
    $fresh[$client][] = time();
    write_guarded($path, json_encode($fresh));
}

/** A free place to wait, held until the reply ends, or null. */
function wait_slot()
{
    for ($i = 0; $i < MAX_WAITS; $i++) {
        $slot = @fopen(folder() . "/wait-$i.php", 'c');
        if ($slot === false) {
            continue;
        }
        if (flock($slot, LOCK_EX | LOCK_NB)) {
            if (fstat($slot)['size'] === 0) {
                fwrite($slot, GUARD);
            }
            return $slot;
        }
        fclose($slot);
    }
    return null;
}

function check_token(array $room, string $token)
{
    if (!hash_equals($room['token'], hash('sha256', $token))) {
        reply(403);
    }
}

/** A room of the host who holds [token], kept listed; or the reply ends. */
function own_room(string $id, string $token): array
{
    $room = load('room', $id);
    if ($room === null) {
        reply(404);
    }
    check_token($room, $token);
    $room['seen'] = time();
    return $room;
}

$method = $_SERVER['REQUEST_METHOD'] ?? '';
if ($method === 'GET') {
    if (!isset($_GET['rooms'])) {
        reply(200, ['lobby' => 1]);
    }
    $protocol = number_field('rooms', 1, 255);
    // Read as they are: every file is moved in whole. Only a writer drops
    // the stale ones.
    $rooms = rooms();
    // The newest first, as many as a list shows.
    uasort($rooms, function ($a, $b) {
        return $b['opened'] <=> $a['opened'];
    });
    $listed = [];
    foreach ($rooms as $id => $room) {
        if ($room['p'] === $protocol && count($listed) < LISTED_ROOMS) {
            $listed[] = ['id' => (string) $id, 'mode' => $room['mode'], 'players' => $room['players'],
                'capacity' => $room['capacity'], 'key' => $room['key']];
        }
    }
    reply(200, ['rooms' => $listed]);
}
if ($method !== 'POST') {
    header('Allow: GET, POST');
    reply(405);
}
// The game's own pages only: another site's form doesn't get to spend the
// caps of its visitors' addresses.
$origin = $_SERVER['HTTP_ORIGIN'] ?? null;
if ($origin !== null) {
    $from = preg_replace('#^https?://#', '', (string) $origin);
    if ($from !== ($_SERVER['HTTP_HOST'] ?? '') && $from !== ($_SERVER['HTTP_X_FORWARDED_HOST'] ?? '')) {
        reply(403);
    }
}

switch ($_POST['action'] ?? null) {
    case 'send':
        list($kind, $id) = target();
        $message = field('m', MESSAGE);
        $client = client();
        locked(function () use ($kind, $id, $message, $client) {
            $record = load($kind, $id);
            if ($record === null) {
                // A mailbox comes with its first message; a room is listed first.
                if ($kind === 'room') {
                    reply(404);
                }
                if (box_count() >= MAX_BOXES) {
                    sweep();
                    if (box_count() >= MAX_BOXES) {
                        reply(503);
                    }
                }
                count_new_box($client);
                $record = ['seen' => time(), 'next' => 1, 'q' => []];
            }
            $recent = array_values(array_filter($record['q'], function ($item) {
                return $item['at'] >= time() - WINDOW_SECONDS;
            }));
            $own = array_filter($recent, function ($item) use ($client) {
                return $item['client'] === $client;
            });
            if (count($recent) >= MAX_MESSAGES || count($own) >= MAX_MESSAGES_PER_CLIENT) {
                reply(429);
            }
            $recent[] = ['n' => $record['next']++, 'm' => $message, 'client' => $client, 'at' => time()];
            $record['q'] = $recent;
            if ($kind === 'box') {
                $record['seen'] = time();
            }
            save($kind, $id, $record);
        });
        reply(204);

    case 'wait':
        list($kind, $id) = target();
        $after = (int) field('after', NUMBER);
        if ($kind === 'room') {
            // The host's wait keeps its room listed.
            $token = field('token', TOKEN);
            locked(function () use ($id, $token) {
                save('room', $id, own_room($id, $token));
            });
        }
        // Held until the reply ends; without one, a look and back.
        $slot = wait_slot();
        @set_time_limit(POLL_SECONDS + 10);
        $deadline = microtime(true) + ($slot === null ? 0 : POLL_SECONDS);
        while (true) {
            $record = load($kind, $id);
            if ($record === null && $kind === 'room') {
                reply(404);
            }
            $news = [];
            foreach ($record['q'] ?? [] as $item) {
                // Who sent it, and when, stay here.
                if ($item['n'] > $after) {
                    $news[] = ['n' => $item['n'], 'm' => $item['m']];
                }
            }
            if ($news) {
                reply(200, ['q' => $news]);
            }
            if (microtime(true) >= $deadline) {
                reply(204);
            }
            usleep(POLL_STEP_MICROSECONDS);
        }

    case 'open':
        $protocol = number_field('p', 1, 255);
        $seats = seat_fields();
        $key = field('key', PUBLIC_KEY);
        $client = client();
        $id = bin2hex(random_bytes(8));
        $token = bin2hex(random_bytes(16));
        locked(function () use ($protocol, $seats, $key, $client, $id, $token) {
            $rooms = sweep();
            $own = array_filter($rooms, function ($room) use ($client) {
                return $room['client'] === $client;
            });
            if (count($rooms) >= MAX_ROOMS || count($own) >= MAX_ROOMS_PER_CLIENT) {
                reply(429);
            }
            save('room', $id, $seats + [
                'token' => hash('sha256', $token),
                'client' => $client,
                'p' => $protocol,
                'key' => $key,
                'opened' => time(),
                'seen' => time(),
                'next' => 1,
                'q' => [],
            ]);
        });
        reply(200, ['room' => $id, 'token' => $token]);

    case 'update':
        $id = field('room', ROOM_ID);
        $token = field('token', TOKEN);
        $seats = seat_fields();
        locked(function () use ($id, $token, $seats) {
            save('room', $id, $seats + own_room($id, $token));
        });
        reply(204);

    case 'close':
        $id = field('room', ROOM_ID);
        $token = field('token', TOKEN);
        locked(function () use ($id, $token) {
            if (load('room', $id) !== null) {
                own_room($id, $token);
                @unlink(path('room', $id));
            }
        });
        reply(204);
}
reply(400);
