import 'dart:ui';

/// The side a fighter is on. Its fighters wear its colour, and their health
/// bars show it, so who is with whom shows at a glance.
enum Team {
  left('blue', Color(0xFF3478DC)),
  right('red', Color(0xFFCE3A30));

  /// The colour's name in the fighters' sheets.
  final String colorName;

  /// The vests' colour in the sheets that tool/sprites draws.
  final Color color;

  const Team(this.colorName, this.color);

  /// The team a roster numbers 0 or 1. Any number but 0 is the right one,
  /// as a match puts it there.
  static Team of(int number) => number == 0 ? left : right;

  /// The team this one fights.
  Team get opponent => this == left ? right : left;

  /// What the menus call the team: by the colour it wears.
  String get title => '${colorName.toUpperCase()} TEAM';
}
