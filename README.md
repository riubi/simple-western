# 🤠 Simple Western

A **2D pixel-art western shooter** built with **Flutter & Flame**. Engage in thrilling duels, battle against AI bots,
and test your skills in fast-paced shootouts!

[🎮 Play the demo](https://western.clu.by/)

![Gameplay Screenshot](docs/screenshot.png)

---

## 🎯 **Modes**

Pick one or two players in the lobby with `< 1 PLAYER >`.

- **Duel**: alone against a bot, or two players against each other, in the desert, a red canyon, on Boot Hill among
  the graves, at a ranch or in the town.
- **Survival**: alone or together, hold the town's main street against waves of bandits, each bigger and quicker
  than the last. Every fifth wave the gang's boss rides in first, with a shotgun and plenty of health. You get some
  health, a full clip and another stick of dynamite back between waves.
- **Online Duel** (in a browser): two players on two devices, connected directly over WebRTC. One player hosts
  and sends the invite link to the other (any messenger works, or the other phone scans the QR). The guest's answer
  comes back by itself through the site's lobby (`web/lobby.php`), sealed with a key only the invite carries, so
  the site sees nothing but ciphertext for a few minutes. Where the lobby doesn't run, the guest sends the answer
  code back and the host pastes it. The duel starts as soon as the browsers connect.

  A host can also **open a room**: it shows up in the other players' **FIND A ROOM** list (mode and seats only),
  and they come in with the six-character room code the host gives them, no link needed. The code is checked by
  the host's browser and travels sealed to it, so the site never sees it; the site caps how many
  knocks a room takes, which keeps codes from being guessed.

Every round lays the cover out anew. It stays fair: each team gets the same cover, about as far from it and on the same
rows, just not where a mirror would put it, and a few pieces stand on the middle line.

Red **powder barrels**, marked with a cross, blow up when shot: everyone near is hurt, the cover around takes a
beating and the barrels nearby go up too. Plain wooden barrels only break.

Players carry two sticks of **dynamite** (three at most); bots carry none. A stick flies over the cover and comes to
lie at the feet of the nearest enemy ahead of you, near your line; with no one there, it lands a good way ahead,
further up or down the street if you throw it while walking up or down. It blows up like a powder barrel two seconds
after the throw. Bots notice a lit stick only once its sparks hurry, and run from it if they are quick enough.

The horses tied up along the town's street or grazing at the ranch don't like gunfire: a bullet close by or any blast
and they bolt, coming back once it goes quiet.

---

## 🕹 **Controls**

| Player         | Movement     | Shoot         | Reload  | Dynamite | Pause    |
|----------------|--------------|---------------|---------|----------|----------|
| **P1 (Left)**  | `WASD`       | `Space`       | `R`     | `E`      | `Esc`    |
| **P2 (Right)** | `Arrow Keys` | `Right Shift` | `Enter` | `/`      | `Esc`    |

### 📱 Phones and tablets

The game also runs on touch screens, in landscape. Move with the stick in the bottom-left corner, shoot, reload
and throw dynamite (`TNT`) with the buttons on the right, pause with `II`. On touch screens the modes for one player are available: the others need
two players on one keyboard.

The web build is a PWA: open it in a phone's browser and add it to the home screen to play full screen, offline.

💡 **Tip**: Watch your ammo! Running out in the middle of a duel can be deadly.

---

## 🛠 **Tech Stack**

- **Flutter** (game framework)
- **Flame** (game engine)
- **Dart** (programming language)
- **Pixel-art assets** (custom & Fiverr artists)

---

## 📥 **Installation & Setup**

### 🛠 Install Flutter & Dart

Ensure you have Flutter installed. If not, follow these steps:

1. **Download & Install Flutter**: [Flutter Installation Guide](https://docs.flutter.dev/get-started/install)
2. **Set up Dart** (comes with Flutter)
3. **Check installation**:

```sh
flutter doctor
```

### 📦 Install Dependencies

```sh
flutter pub get
```

### 🏃 Run the game

```sh
flutter run
```

### 🔧 Build for Web

```sh
flutter build web
```

### ✅ Checks

The same checks run in CI on every pull request:

```sh
dart format --output=none --set-exit-if-changed lib test
dart analyze --fatal-infos
flutter test
```
