import 'package:flame/components.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/object/bottle.dart';
import 'package:simple_western/object/common_object.dart';
import 'package:simple_western/object/scenery.dart';

/// A table standing in a saloon, bottles and a glass on it. Players walk
/// round it, bullets fly over it, but they break what stands on it.
class SaloonTable extends CommonObject {
  /// Where the bottles stand on its top, in its image's art pixels, as
  /// tool/sprites/saloon.py draws it.
  static const _spots = [(3, 4), (6, 4), (9, 4), (12, 3)];

  final List<Bottle> _bottles = [];

  SaloonTable(Vector2 position) : super(position, CommonObjectAsset.table);

  /// What stands on it still.
  Iterable<Bottle> get bottles => _bottles.where((bottle) => !bottle.isBroken);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _bottles.addAll(Bottle.setOut(this, _spots, filled: .55));
    for (final bottle in _bottles) {
      parent?.add(bottle);
    }
  }

  @override
  void onRemove() {
    for (final bottle in _bottles) {
      bottle.removeFromParent();
    }
    super.onRemove();
  }
}

/// A cabinet of bottles standing past a saloon's side wall: bullets that
/// fly that far break the bottles on its shelves.
class Cabinet extends Scenery {
  /// Where the bottles stand on its shelves, in its image's art pixels, as
  /// tool/sprites/saloon.py draws it.
  static const _shelves = [10, 18, 26];
  static const _across = [3, 7, 11, 15];

  final List<Bottle> _bottles = [];

  Cabinet(Vector2 position) : super(position, CommonObjectAsset.cabinet);

  /// What stands on its shelves still.
  Iterable<Bottle> get bottles => _bottles.where((bottle) => !bottle.isBroken);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _bottles.addAll(Bottle.setOut(this, [
      for (final shelf in _shelves)
        for (final x in _across) (x, shelf),
    ]));
    for (final bottle in _bottles) {
      parent?.add(bottle);
    }
  }

  @override
  void onRemove() {
    for (final bottle in _bottles) {
      bottle.removeFromParent();
    }
    super.onRemove();
  }
}
