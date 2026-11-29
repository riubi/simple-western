import 'package:flutter/material.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/screens/widgets/game_text.dart';

/// The roster of a game being put together: both teams and who drives every
/// fighter. The host of an online game and anyone in a custom game edit it
/// through the callbacks; a joining guest gets it read-only, to watch the
/// lobby fill up.
class RosterPanel extends StatelessWidget {
  static const _fontSize = 14.0;
  static const _columnGap = 48.0;
  static const _rowGap = 6.0;

  final List<RosterEntry> roster;

  /// This device's driver tag: its entries are marked as its own.
  final String myDriver;

  final void Function(int id)? onCycleFighter;
  final void Function(int id)? onMoveTeam;
  final void Function(int id)? onRemove;

  /// Which entries may be removed; the host can't drop itself, for one.
  final bool Function(RosterEntry entry)? canRemove;

  const RosterPanel({
    required this.roster,
    required this.myDriver,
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
        return ordinal > 1 ? 'YOU ($ordinal)' : 'YOU';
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
        for (final team in [0, 1]) ...[
          if (team == 1) const SizedBox(width: _columnGap),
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
        GameText(entry.fighter.name.toUpperCase(), fontSize: _fontSize),
        if (onCycleFighter != null)
          TapText(' >',
              fontSize: _fontSize, onTap: () => onCycleFighter!(entry.id)),
        GameText('  $driver', fontSize: _fontSize),
        if (onMoveTeam != null)
          TapText('  <->',
              fontSize: _fontSize, onTap: () => onMoveTeam!(entry.id)),
        if (removable)
          TapText('  X', fontSize: _fontSize, onTap: () => onRemove!(entry.id)),
      ],
    );
  }
}
