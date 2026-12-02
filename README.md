# 🤠 Simple Western

A 2D pixel-art western shooter built with Flutter and Flame: duels and waves of bandits, on one keyboard or online.

[🎮 Play the demo](https://western.clu.by/)

![Gameplay Screenshot](docs/screenshot.png)

## 🎯 Modes

- **Duel**: last team standing wins. Set up the teams in **PLAY**: fighters, guns, bots and a second player on the same
  keyboard.
- **Survival**: hold the town's main street against waves of bandits, each harder than the last, with a boss every
  fifth wave.
- **Night**: your side against as many bots as you add, after dark. Only lamps, muzzle flashes, blasts and bullets
  light the arena: the bandits show only in the light, and they don't see you in the dark either unless you come close
  or fire. A shot through a lamp's glass puts it out.
- **Online game** (in a browser): a duel or a survival with players on other devices. **HOST A GAME** and send the
  invite link, show its QR, or open a room; the others go to **JOIN A GAME** and pick the room and type its code, or
  join by the link.

Every round lays the cover out anew, the same for both teams. Red powder barrels blow up when shot, a stick of
dynamite lands at the feet of the nearest enemy ahead, and the horses bolt at gunfire. Bullets now and then ricochet
off stone and iron, and at the railroad station a train comes through every so often, running down whoever is still
on the rails. In the saloon the fight is indoors, behind upturned tables, stoves and pianos, and stray shots shatter
the bottles and the mirror.

## 🕹 Controls

| Player         | Move         | Shoot         | Reload  | Dynamite | Pause |
|----------------|--------------|---------------|---------|----------|-------|
| **P1 (Left)**  | `WASD`       | `Space`       | `R`     | `E`      | `Esc` |
| **P2 (Right)** | `Arrow Keys` | `Right Shift` | `Enter` | `/`      | `Esc` |

On phones and tablets, in landscape: the stick bottom left moves, the buttons on the right shoot, reload and throw
dynamite (`TNT`), and `II` pauses. The web build is a PWA: add it to the home screen to play full screen, offline.

## 🛠 Run

With [Flutter](https://docs.flutter.dev/get-started/install) installed:

```sh
flutter pub get
flutter run            # or: flutter build web
```

The checks CI runs on every pull request:

```sh
dart format --output=none --set-exit-if-changed lib test
dart analyze --fatal-infos
flutter test
```
