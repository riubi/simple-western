/// The modes for one person and for two share their names: the lobby lists
/// only those for as many people as play.
enum GameMode {
  pve('Duel'),
  survival('Survival'),
  pvp('Duel'),
  survivalCoop('Survival');

  const GameMode(this.title);

  final String title;

  /// Whether two people play on one keyboard.
  bool get needsTwoPlayers => switch (this) {
        pve || survival => false,
        pvp || survivalCoop => true,
      };

  /// Whether bandits come at the players in waves, in the town.
  bool get isSurvival => this == survival || this == survivalCoop;
}
