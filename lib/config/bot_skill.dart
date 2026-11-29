/// How quick and how tough a bot is.
class BotSkill {
  /// The least time, in seconds, the bot takes to think again after it
  /// sets off somewhere: the longer, the slower it lines up for a shot.
  final double reactionTime;

  /// Hit points, or null for as many as a person has.
  final int? hp;

  /// Whether the bot stops going up or down as soon as it is on its
  /// target's line, rather than only when it next thinks, and so often
  /// walks past it.
  final bool stopsOnLine;

  const BotSkill({this.reactionTime = .3, this.hp, this.stopsOnLine = false});

  /// As quick and as tough as the bot in a duel.
  static const duelist = BotSkill();
}
