enum GameMode {
  pve('Duel vs Bot'),
  pvp('Players Duel'),
  battle('Team Showdown');

  const GameMode(this.title);

  final String title;

  /// Whether two people play on one keyboard.
  bool get needsTwoPlayers => this != GameMode.pve;
}
