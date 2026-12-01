import 'dart:math';

extension Between on Random {
  /// A number from [from] up to [to].
  double between(double from, double to) => from + nextDouble() * (to - from);
}
