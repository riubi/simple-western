import 'package:simple_western/behavioral/ironclad.dart';
import 'package:simple_western/object/common_object.dart';

/// Cover of iron, such as a saloon's stove: bullets strike sparks off it
/// and may glance off it, but never break it.
class IronObject extends CommonObject with Ironclad {
  IronObject(super.position, super.asset);
}
