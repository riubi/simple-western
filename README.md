# 🤠 Simple Western

A **2D pixel-art western shooter** built with **Flutter & Flame**. Engage in thrilling duels, battle against AI bots,
and test your skills in fast-paced shootouts!

[🎮 Play the demo](https://western.clu.by/)

![Gameplay Screenshot](docs/screenshot.png)

---

## 🎯 **Modes**

Pick one or two players in the lobby with `< 1 PLAYER >`.

- **Duel**: alone against a bot, or two players against each other.
- **Survival**: alone or together, hold the town's main street against waves of bandits, each bigger and quicker
  than the last. You get some health and a full clip back between waves.
- **Online Duel** (in a browser): two players on two devices, connected directly over WebRTC — there is no server.
  One player hosts and sends the shown code to the other (any messenger works); the guest pastes it, sends the
  answer code back, and the host pastes that. The duel starts as soon as the browsers connect.

Red **powder barrels**, marked with a cross, blow up when shot: everyone near is hurt, the cover around takes a
beating and the barrels nearby go up too. Plain wooden barrels only break.

---

## 🕹 **Controls**

| Player         | Movement     | Shoot         | Reload  | Pause    |
|----------------|--------------|---------------|---------|----------|
| **P1 (Left)**  | `WASD`       | `Space`       | `R`     | `Esc`    |
| **P2 (Right)** | `Arrow Keys` | `Right Shift` | `Enter` | `Esc`    |

### 📱 Phones and tablets

The game also runs on touch screens, in landscape. Move with the stick in the bottom-left corner, shoot and reload
with the buttons on the right, pause with `II`. On touch screens the modes for one player are available: the others need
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
