import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/config/weapon.dart';

/// Who a fighter in a match is and who drives it. The host of an online
/// game builds the roster and shares it in the start message; offline games
/// build one locally, so both kinds of matches start from the same thing.
class RosterEntry {
  /// Stable inside a setup: the gameplay messages tag their player with it.
  final int id;
  final Fighter fighter;
  final Weapon weapon;

  /// 0 is the left team, 1 the right one: the number the messages carry.
  final int team;

  /// [MatchSetup.hostDriver], [MatchSetup.botDriver], or a guest's peer id
  /// as a string.
  final String driver;

  const RosterEntry({
    required this.id,
    required this.fighter,
    required this.team,
    required this.driver,
    this.weapon = Weapon.revolver,
  });

  /// The team [team] numbers.
  Team get side => Team.of(team);

  RosterEntry copyWith(
          {Fighter? fighter, Weapon? weapon, int? team, String? driver}) =>
      RosterEntry(
        id: id,
        fighter: fighter ?? this.fighter,
        weapon: weapon ?? this.weapon,
        team: team ?? this.team,
        driver: driver ?? this.driver,
      );

  Map<String, dynamic> toJson() =>
      {'i': id, 'f': fighter.name, 'w': weapon.name, 't': team, 'd': driver};

  /// A peer from before the guns came reports none: its fighters carry the
  /// revolver.
  factory RosterEntry.fromJson(Map<String, dynamic> json) {
    final fighterName = json['f'];
    final weaponName = json['w'];
    return RosterEntry(
      id: (json['i'] as num).toInt(),
      fighter: Fighter.values.firstWhere((f) => f.name == fighterName,
          orElse: () => Fighter.drifter),
      weapon: Weapon.values.firstWhere((w) => w.name == weaponName,
          orElse: () => Weapon.revolver),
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

  /// A survival puts everyone in one team; the bandits come in waves.
  final bool survival;

  const MatchSetup(
      {required this.seed, required this.roster, this.survival = false});

  /// The team [entry] fights in: a survival puts everyone in the left one,
  /// against the bandits.
  Team teamOf(RosterEntry entry) => survival ? Team.left : entry.side;

  int fightersIn(int team) =>
      roster.where((entry) => entry.team == team).length;

  /// The team with fewer fighters; the right one on a tie.
  int get smallerTeam => fightersIn(1) <= fightersIn(0) ? 1 : 0;

  /// Whether no more fighters fit: the arena holds [maxPerTeam] rows, so a
  /// survival's one team fills it alone.
  bool get isFull => survival
      ? roster.length >= maxPerTeam
      : fightersIn(0) >= maxPerTeam && fightersIn(1) >= maxPerTeam;

  bool get canStart => fightersIn(0) > 0 && fightersIn(1) > 0;

  /// The first fighter nobody plays yet, so the fighters look different.
  Fighter nextFighter() {
    final taken = {for (final entry in roster) entry.fighter};
    return Fighter.values.firstWhere((fighter) => !taken.contains(fighter),
        orElse: () {
      return Fighter.values.reduce((a, b) =>
          roster.where((e) => e.fighter == a).length <=
                  roster.where((e) => e.fighter == b).length
              ? a
              : b);
    });
  }

  int _nextId() => roster.isEmpty
      ? 0
      : roster.map((e) => e.id).reduce((a, b) => a > b ? a : b) + 1;

  /// Adds a fighter for [driver] to the smaller team, or to the other one
  /// when it is full.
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
      survival: survival,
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
        survival: survival,
        roster: [
          for (final entry in roster)
            if (entry.id != id) entry
        ],
      );

  MatchSetup cycledFighter(int id) => _edited(
      id,
      (entry) => entry.copyWith(
          fighter: Fighter
              .values[(entry.fighter.index + 1) % Fighter.values.length]));

  MatchSetup cycledWeapon(int id) => _edited(
      id,
      (entry) => entry.copyWith(
          weapon:
              Weapon.values[(entry.weapon.index + 1) % Weapon.values.length]));

  MatchSetup _edited(int id, RosterEntry Function(RosterEntry) change) =>
      MatchSetup(
        seed: seed,
        survival: survival,
        roster: [
          for (final entry in roster)
            if (entry.id == id) change(entry) else entry,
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

  MatchSetup movedToTeam(int id, int team) =>
      _edited(id, (entry) => entry.copyWith(team: team));

  MatchSetup withSeed(int seed) =>
      MatchSetup(seed: seed, roster: roster, survival: survival);

  /// Everyone in one team, trimmed to what the arena holds: the people
  /// first, then the bots. Unchanged when the people alone don't fit.
  MatchSetup toSurvival() {
    final humans = <RosterEntry>[];
    final bots = <RosterEntry>[];
    for (final entry in roster) {
      (entry.driver == botDriver ? bots : humans).add(entry.copyWith(team: 0));
    }
    if (humans.length > maxPerTeam) {
      return this;
    }
    return MatchSetup(
      seed: seed,
      survival: true,
      roster: [...humans, ...bots.take(maxPerTeam - humans.length)],
    );
  }

  /// Back to two teams; a right team nobody is on gets a bot to shoot at.
  MatchSetup toDuel() {
    final next = MatchSetup(seed: seed, roster: roster);
    return next.fightersIn(1) == 0 ? next.added(botDriver) : next;
  }

  Map<String, dynamic> toJson() => {
        'seed': seed,
        'sv': survival,
        'r': [for (final entry in roster) entry.toJson()],
      };

  factory MatchSetup.fromJson(Map<String, dynamic> json) => MatchSetup(
        seed: (json['seed'] as num).toInt(),
        survival: json['sv'] == true,
        roster: [
          for (final entry in json['r'] as List)
            RosterEntry.fromJson((entry as Map).cast<String, dynamic>()),
        ],
      );
}
