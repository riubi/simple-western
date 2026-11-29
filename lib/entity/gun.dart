/// Ammo bookkeeping for a revolver. Sounds and bullets are up to the owner.
class Gun {
  static const clipSize = 5;

  final List<void Function(int bullets)> _clipListeners = [];
  int _bullets = clipSize;

  int get bullets => _bullets;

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
    if (_bullets >= clipSize) {
      return false;
    }

    _bullets++;
    _notifyClipListeners();
    return true;
  }

  /// Fills the clip at once, as between waves.
  void refill() {
    if (_bullets >= clipSize) {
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
