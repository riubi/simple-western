import 'package:flame/extensions.dart';
import 'package:flutter/material.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/config/weapon.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:simple_western/screens/widgets/sheet_frame.dart';

/// The roster of a game being put together: a column of cards for each
/// team, edged in its colour, one for every fighter, with its portrait, its
/// gun and who drives it. Editable where the callbacks are given, read-only
/// for a joining guest.
class RosterPanel extends StatelessWidget {
  static const _headerSize = 16.0;
  static const _nameSize = 20.0;
  static const _detailSize = 14.0;

  /// Three units for each of the sheets' art pixels, so they stay crisp.
  static const _portraitScale = 3.0;

  /// Every card is as wide, so the teams line up whoever is in them.
  static const _cardWidth = 360.0;
  static const _teamEdgeWidth = 4.0;

  /// A card's frame and fill, for the other boxes beside the cards too.
  static const cardFrameWidth = 2.0;
  static const cardFill = Color(0x26000000);
  static const _columnGap = 24.0;
  static const _rowGap = 8.0;

  /// How wide the panel is with [teams] columns of cards.
  static double widthOf(int teams) =>
      teams * _cardWidth + (teams - 1) * _columnGap;

  final List<RosterEntry> roster;

  /// This device's driver tag: its entries are marked as its own.
  final String myDriver;

  /// Shown at this device's entries, first player to last. Empty on a touch
  /// screen.
  final List<String> localKeyHints;

  /// A survival setup shows only its own team.
  final List<int> teams;

  final void Function(int id)? onCycleFighter;
  final void Function(int id)? onCycleWeapon;
  final void Function(int id)? onMoveTeam;
  final void Function(int id)? onRemove;

  /// Which entries may be removed; the host can't drop itself, for one.
  final bool Function(RosterEntry entry)? canRemove;

  /// Which entries may change team; at night people stay in theirs.
  final bool Function(RosterEntry entry)? canMove;

  const RosterPanel({
    required this.roster,
    required this.myDriver,
    this.localKeyHints = const [],
    this.teams = const [0, 1],
    this.onCycleFighter,
    this.onCycleWeapon,
    this.onMoveTeam,
    this.onRemove,
    this.canRemove,
    this.canMove,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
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
      spacing: _columnGap,
      children: [
        for (final team in teams)
          Column(
            mainAxisSize: MainAxisSize.min,
            spacing: _rowGap,
            children: [
              GameText(_teamName(team),
                  isTitle: true,
                  fontSize: _headerSize,
                  color: teams.length == 1 ? null : Team.of(team).color),
              // An empty team keeps its width, so the other doesn't move.
              const SizedBox(width: _cardWidth),
              for (final entry in roster.where((e) => e.team == team))
                _card(entry, driverOf(entry)),
            ],
          ),
      ],
    );
  }

  String _teamName(int team) =>
      teams.length == 1 ? 'YOUR POSSE' : Team.of(team).title;

  Widget _card(RosterEntry entry, String driver) {
    final cycleFighter = onCycleFighter;
    final cycleWeapon = onCycleWeapon;
    final moveTeam = onMoveTeam;
    final remove = onRemove;

    const edge =
        BorderSide(color: GameMenu.dimFrameColor, width: cardFrameWidth);
    return Container(
      width: _cardWidth,
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      decoration: BoxDecoration(
        color: cardFill,
        border: Border(
          left: BorderSide(color: entry.side.color, width: _teamEdgeWidth),
          top: edge,
          right: edge,
          bottom: edge,
        ),
      ),
      child: Row(
        spacing: 6,
        children: [
          _Portrait(entry.fighter, entry.weapon, entry.side,
              scale: _portraitScale),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Choice(
                  entry.fighter.name.toUpperCase(),
                  fontSize: _nameSize,
                  onTap: cycleFighter == null
                      ? null
                      : () => cycleFighter(entry.id),
                ),
                _Choice(
                  entry.weapon.name.toUpperCase(),
                  fontSize: _detailSize,
                  isTitle: true,
                  onTap:
                      cycleWeapon == null ? null : () => cycleWeapon(entry.id),
                ),
                GameText(driver, fontSize: _detailSize),
              ],
            ),
          ),
          if (moveTeam != null && (canMove?.call(entry) ?? true))
            CardAction('<->', onTap: () => moveTeam(entry.id)),
          if (remove != null && (canRemove?.call(entry) ?? true))
            CardAction('X', onTap: () => remove(entry.id)),
        ],
      ),
    );
  }
}

/// A pick that steps to the next one on a tap anywhere on it, between
/// arrows that say so. Without [onTap] it is only the label.
class _Choice extends StatelessWidget {
  final String label;
  final double fontSize;
  final bool isTitle;
  final VoidCallback? onTap;

  const _Choice(this.label,
      {required this.fontSize, this.isTitle = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    final text = GameText(label, isTitle: isTitle, fontSize: fontSize);
    if (tap == null) {
      return text;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        // The whole line answers, not only its letters: a finger is broad.
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: Row(
          children: [
            GameText('<', fontSize: fontSize),
            Expanded(child: Center(child: text)),
            GameText('>', fontSize: fontSize),
          ],
        ),
      ),
    );
  }
}

/// A small framed button on a card, such as to move the fighter to the
/// other team.
class CardAction extends StatelessWidget {
  static const _fontSize = 14.0;

  final String label;
  final VoidCallback onTap;

  const CardAction(this.label, {required this.onTap, super.key});

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              border: Border.all(
                  color: GameMenu.dimFrameColor,
                  width: RosterPanel.cardFrameWidth),
            ),
            child: GameText(label, fontSize: _fontSize),
          ),
        ),
      );
}

/// The first frame of the idle sheet in the team's colours with the gun's
/// over it, close up on the figure, on a patch of ground lit in the team's
/// colour.
class _Portrait extends StatelessWidget {
  /// Where the figure and any gun are in a 32 by 32 frame.
  static const _figure = Rect.fromLTWH(6, 7, 24, 24);
  static final _frame = PlayerAnimationSet.size.toSize();

  final Fighter fighter;
  final Weapon weapon;
  final Team team;
  final double scale;

  const _Portrait(this.fighter, this.weapon, this.team, {required this.scale});

  @override
  Widget build(BuildContext context) {
    final set = PlayerAnimationSet.of(fighter, team: team, weapon: weapon);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0x00000000), team.color.withValues(alpha: .3)],
        ),
        border: Border.all(color: GameMenu.dimFrameColor),
      ),
      child: Stack(
        children: [
          for (final sheet in [set.standing.fighter, set.standing.gun])
            if (sheet != null)
              SheetFrame(sheet, frameSize: _frame, crop: _figure, scale: scale),
        ],
      ),
    );
  }
}
