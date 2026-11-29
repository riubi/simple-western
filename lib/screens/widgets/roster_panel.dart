import 'package:flutter/material.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/screens/widgets/game_text.dart';

/// The roster of a game being put together: both teams and who drives every
/// fighter. The host of an online game and anyone setting up a local one
/// edit it through the callbacks; a joining guest gets it read-only, to
/// watch the lobby fill up.
class RosterPanel extends StatelessWidget {
  static const _fontSize = 14.0;
  static const _portraitSize = 28.0;
  static const _columnGap = 48.0;
  static const _rowGap = 6.0;

  final List<RosterEntry> roster;

  /// This device's driver tag: its entries are marked as its own.
  final String myDriver;

  /// The keys this device's players play with, first to last, shown at
  /// their entries: WASD, arrows. Empty on a touch screen.
  final List<String> localKeyHints;

  /// The teams shown, left to right; a survival setup shows only its own.
  final List<int> teams;

  final void Function(int id)? onCycleFighter;
  final void Function(int id)? onMoveTeam;
  final void Function(int id)? onRemove;

  /// Which entries may be removed; the host can't drop itself, for one.
  final bool Function(RosterEntry entry)? canRemove;

  const RosterPanel({
    required this.roster,
    required this.myDriver,
    this.localKeyHints = const [],
    this.teams = const [0, 1],
    this.onCycleFighter,
    this.onMoveTeam,
    this.onRemove,
    this.canRemove,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // The second entry one device drives reads as its second player.
    final seen = <String, int>{};
    String driverOf(RosterEntry entry) {
      final ordinal = seen[entry.driver] = (seen[entry.driver] ?? 0) + 1;
      if (entry.driver == myDriver) {
        final hint = ordinal <= localKeyHints.length
            ? ' · ${localKeyHints[ordinal - 1]}'
            : '';
        return 'YOU$hint';
      }
      if (entry.driver == MatchSetup.botDriver) {
        return 'BOT';
      }
      if (entry.driver == MatchSetup.hostDriver) {
        return 'HOST';
      }
      return 'PLAYER ${entry.driver}';
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final team in teams) ...[
          if (team != teams.first) const SizedBox(width: _columnGap),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GameText(team == 0 ? 'LEFT TEAM' : 'RIGHT TEAM',
                  fontSize: _fontSize),
              const SizedBox(height: _rowGap),
              for (final entry in roster.where((e) => e.team == team))
                Padding(
                  padding: const EdgeInsets.only(top: _rowGap),
                  child: _row(entry, driverOf(entry)),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _row(RosterEntry entry, String driver) {
    final removable = onRemove != null && (canRemove?.call(entry) ?? true);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onCycleFighter != null)
          TapText('< ',
              fontSize: _fontSize, onTap: () => onCycleFighter!(entry.id)),
        _Portrait(entry.fighter, size: _portraitSize),
        GameText(' ${entry.fighter.name.toUpperCase()}  $driver',
            fontSize: _fontSize),
        if (onCycleFighter != null)
          TapText(' >',
              fontSize: _fontSize, onTap: () => onCycleFighter!(entry.id)),
        if (onMoveTeam != null)
          TapText('  <->',
              fontSize: _fontSize, onTap: () => onMoveTeam!(entry.id)),
        if (removable)
          TapText('  X', fontSize: _fontSize, onTap: () => onRemove!(entry.id)),
      ],
    );
  }
}

/// The fighter's face: the first frame of its idle sheet, pixels unsmoothed.
class _Portrait extends StatelessWidget {
  final Fighter fighter;
  final double size;

  const _Portrait(this.fighter, {required this.size});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: ClipRect(
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1 / PlayerAnimationSet.idleTimes.length,
            child: Image.asset(
              'assets/images/fighters/${fighter.name}-idle.png',
              height: size,
              fit: BoxFit.fitHeight,
              filterQuality: FilterQuality.none,
            ),
          ),
        ),
      );
}
