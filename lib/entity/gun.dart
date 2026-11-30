import 'package:simple_western/config/weapon.dart';

/// Ammo bookkeeping for a [weapon]. Sounds and bullets are up to the owner.
class Gun {
  final Weapon weapon;

  final List<void Function(int bullets)> _clipListeners = [];
  late int _bullets = clipSize;

  Gun(this.weapon);

  int get clipSize => weapon.clipSize;

  int get bullets => _bullets;

  bool get isFull => _bullets >= clipSize;

  /// Spends a bullet. Returns false when the clip is empty.
  bool shoot() {
    if (_bullets <= 0) {
      return false;
    }

    _bullets--;
    _notifyClipListeners();
    return true;
  }

  /// Loads one bullet. Returns false when the clip is already full.
  bool reload() {
    if (isFull) {
      return false;
    }

    _bullets++;
    _notifyClipListeners();
    return true;
  }

  /// Fills the clip at once, as between waves.
  void refill() {
    if (isFull) {
      return;
    }

    _bullets = clipSize;
    _notifyClipListeners();
  }

  void addClipListener(void Function(int bullets) listener) =>
      _clipListeners.add(listener);

  void removeClipListener(void Function(int bullets) listener) =>
      _clipListeners.remove(listener);

  void _notifyClipListeners() {
    for (final listener in List.of(_clipListeners)) {
      listener(_bullets);
    }
  }
}
