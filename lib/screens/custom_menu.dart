import 'dart:math';

import 'package:flutter/material.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/roster_panel.dart';

/// The custom game lobby: the same team setup as the online host's, all
/// driven from this device. One or two people on the keyboard (one on a
/// touch screen), the rest of both teams bots.
class CustomMenu extends StatefulWidget {
  final bool isTouchDevice;
  final void Function(MatchSetup setup) onStart;
  final VoidCallback onBack;

  const CustomMenu({
    required this.isTouchDevice,
    required this.onStart,
    required this.onBack,
    super.key,
  });

  @override
  State<CustomMenu> createState() => _CustomMenuState();
}

class _CustomMenuState extends State<CustomMenu> {
  late MatchSetup _setup = MatchSetup(
    seed: Random().nextInt(1 << 31),
    roster: const [
      RosterEntry(
          id: 0,
          fighter: Fighter.drifter,
          team: 0,
          driver: MatchSetup.hostDriver),
      RosterEntry(
          id: 1,
          fighter: Fighter.outlaw,
          team: 1,
          driver: MatchSetup.botDriver),
    ],
  );

  int get _humans => _setup.roster
      .where((entry) => entry.driver == MatchSetup.hostDriver)
      .length;

  void _addBot() => setState(() => _setup = _setup.added(MatchSetup.botDriver));

  void _addSecondPlayer() =>
      setState(() => _setup = _setup.added(MatchSetup.hostDriver));

  void _moveTeam(int id) =>
      setState(() => _setup = _setup.movedToOtherTeam(id));

  @override
  Widget build(BuildContext context) => GameMenu(
        title: 'CUSTOM GAME',
        content: [
          RosterPanel(
            roster: _setup.roster,
            myDriver: MatchSetup.hostDriver,
            onCycleFighter: (id) =>
                setState(() => _setup = _setup.cycledFighter(id)),
            onMoveTeam: _moveTeam,
            onRemove: (id) => setState(() => _setup = _setup.removed(id)),
            // The one starting the game stays in it.
            canRemove: (entry) => entry.id != 0,
          ),
        ],
        buttons: {
          // Two people can't share a phone screen.
          if (!widget.isTouchDevice && _humans < 2 && !_setup.isFull)
            'ADD SECOND PLAYER': _addSecondPlayer,
          if (!_setup.isFull) 'ADD BOT': _addBot,
          if (_setup.canStart) 'START': () => widget.onStart(_setup),
          'BACK': widget.onBack,
        },
      );
}
