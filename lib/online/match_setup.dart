import 'package:simple_western/config/player_animation_set.dart';

/// Who a fighter in a match is and who drives it. The host of an online
/// game builds the roster and shares it in the start message; offline games
/// build one locally, so both kinds of matches start from the same thing.
class RosterEntry {
  /// Stable inside a setup: the gameplay messages tag their player with it.
  final int id;
  final Fighter fighter;

  /// 0 is the left team, 1 the right one.
  final int team;

  /// [MatchSetup.hostDriver] for the device the game is hosted on (offline,
  /// the only device), [MatchSetup.botDriver] for a bot the host runs, or
  /// a guest's peer id as a string.
  final String driver;

  const RosterEntry({
    required this.id,
    required this.fighter,
    required this.team,
    required this.driver,
  });

  RosterEntry copyWith({Fighter? fighter, int? team, String? driver}) =>
      RosterEntry(
        id: id,
        fighter: fighter ?? this.fighter,
        team: team ?? this.team,
        driver: driver ?? this.driver,
      );

  Map<String, dynamic> toJson() =>
      {'i': id, 'f': fighter.name, 't': team, 'd': driver};

  factory RosterEntry.fromJson(Map<String, dynamic> json) {
    final fighterName = json['f'];
    return RosterEntry(
      id: (json['i'] as num).toInt(),
      fighter: Fighter.values.firstWhere((f) => f.name == fighterName,
          orElse: () => Fighter.drifter),
      team: (json['t'] as num).toInt(),
      driver: json['d'] as String,
    );
  }
}

/// The setup a match starts from: the fighters of both teams, who drives
/// each, and the seed both ends build the same arena from.
class MatchSetup {
  /// The device the game is hosted on drives the entries with this driver.
  static const hostDriver = 'h';

  /// The host runs the bots for everyone.
  static const botDriver = 'b';

  /// The arena fits a team this tall.
  static const maxPerTeam = 4;

  final int seed;
  final List<RosterEntry> roster;

  const MatchSetup({required this.seed, required this.roster});

  int fightersIn(int team) =>
      roster.where((entry) => entry.team == team).length;

  /// The team with fewer fighters; the right one on a tie.
  int get smallerTeam => fightersIn(1) <= fightersIn(0) ? 1 : 0;

  bool get isFull => fightersIn(0) >= maxPerTeam && fightersIn(1) >= maxPerTeam;

  bool get canStart =>
      roster.isNotEmpty &&
      roster.every((entry) => fightersIn(entry.team) <= maxPerTeam) &&
      fightersIn(0) > 0 &&
      fightersIn(1) > 0;

  /// The first fighter nobody plays yet, so the fighters look different.
  Fighter nextFighter() {
    final taken = {for (final entry in roster) entry.fighter};
    return Fighter.values.firstWhere((fighter) => !taken.contains(fighter),
        orElse: () {
      // Everyone is taken: pick the rarest, so the teams still mix.
      return Fighter.values.reduce((a, b) =>
          roster.where((e) => e.fighter == a).length <=
                  roster.where((e) => e.fighter == b).length
              ? a
              : b);
    });
  }

  int _nextId() => roster.isEmpty
      ? 0
      : roster.map((entry) => entry.id).reduce((a, b) => a > b ? a : b) + 1;

  /// Adds a fighter for [driver] to the smaller team, or to the other one
  /// when it is full. Offline the driver is [hostDriver] for a second
  /// player on the keyboard or [botDriver]; online the host passes the
  /// guest's peer id as a string.
  MatchSetup added(String driver, {int? team}) {
    if (isFull) {
      return this;
    }

    var target = team ?? smallerTeam;
    if (fightersIn(target) >= maxPerTeam) {
      target = 1 - target;
    }
    return MatchSetup(
      seed: seed,
      roster: [
        ...roster,
        RosterEntry(
          id: _nextId(),
          fighter: nextFighter(),
          team: target,
          driver: driver,
        ),
      ],
    );
  }

  MatchSetup removed(int id) => MatchSetup(
        seed: seed,
        roster: [
          for (final entry in roster)
            if (entry.id != id) entry
        ],
      );

  /// The next look for the fighter [id], wrapping around.
  MatchSetup cycledFighter(int id) => MatchSetup(
        seed: seed,
        roster: [
          for (final entry in roster)
            if (entry.id == id)
              entry.copyWith(
                  fighter: Fighter.values[
                      (entry.fighter.index + 1) % Fighter.values.length])
            else
              entry,
        ],
      );

  /// Moves the fighter [id] to the other team, unless that one is full.
  MatchSetup movedToOtherTeam(int id) {
    final entry = roster.where((entry) => entry.id == id).firstOrNull;
    if (entry == null || fightersIn(1 - entry.team) >= maxPerTeam) {
      return this;
    }
    return movedToTeam(id, 1 - entry.team);
  }

  MatchSetup movedToTeam(int id, int team) => MatchSetup(
        seed: seed,
        roster: [
          for (final entry in roster)
            if (entry.id == id) entry.copyWith(team: team) else entry,
        ],
      );

  /// The same fighters on a fresh arena: a rematch.
  MatchSetup withSeed(int seed) => MatchSetup(seed: seed, roster: roster);

  Map<String, dynamic> toJson() => {
        'seed': seed,
        'r': [for (final entry in roster) entry.toJson()],
      };

  factory MatchSetup.fromJson(Map<String, dynamic> json) => MatchSetup(
        seed: (json['seed'] as num).toInt(),
        roster: [
          for (final entry in json['r'] as List)
            RosterEntry.fromJson((entry as Map).cast<String, dynamic>()),
        ],
      );
}
