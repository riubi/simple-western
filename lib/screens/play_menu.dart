import 'dart:math';

import 'package:flutter/material.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/mode_switch.dart';
import 'package:simple_western/screens/widgets/roster_panel.dart';

/// The local game setup: every local game is put together here, the same
/// way the online host gathers its roster. A duel edits both teams freely;
/// a survival gathers everyone, bots included, in one team, and the bandits
/// come in waves; a night fight puts the people in one team, against
/// bots.
class PlayMenu extends StatefulWidget {
  /// The slot the game is set up from; it can't be removed.
  static const _starterId = 0;

  final bool isTouchDevice;
  final GameAudio audio;

  final void Function(MatchSetup setup) onStart;
  final VoidCallback onBack;

  const PlayMenu({
    required this.isTouchDevice,
    required this.audio,
    required this.onStart,
    required this.onBack,
    super.key,
  });

  @override
  State<PlayMenu> createState() => _PlayMenuState();
}

class _PlayMenuState extends State<PlayMenu> {
  late MatchSetup _setup = MatchSetup(
    seed: Random().nextInt(1 << 31),
    roster: const [
      RosterEntry(
          id: PlayMenu._starterId,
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

  /// The modes in the order the switch goes through them.
  static const _modes = MatchMode.values;

  bool get _survival => _setup.survival;

  int get _humans => _setup.roster
      .where((entry) => entry.driver == MatchSetup.hostDriver)
      .length;

  /// Two people can't share a phone screen.
  bool get _canAddHuman =>
      !widget.isTouchDevice && _humans < KeyBindingSet.localLabels.length;

  @override
  Widget build(BuildContext context) {
    final hints =
        widget.isTouchDevice ? const <String>[] : KeyBindingSet.localLabels;
    return GameMenu(
      title: 'PLAY',
      audio: widget.audio,
      content: [
        ModeSwitch(mode: _setup.mode, onStep: _stepMode),
        const SizedBox(height: 16),
        RosterPanel(
          roster: _setup.roster,
          myDriver: MatchSetup.hostDriver,
          localKeyHints: hints,
          teams: _survival ? const [0] : const [0, 1],
          onCycleFighter:
              _survival ? null : (id) => _edit((s) => s.cycledFighter(id)),
          onCycleWeapon: (id) => _edit((s) => s.cycledWeapon(id)),
          onMoveTeam:
              _survival ? null : (id) => _edit((s) => s.movedToOtherTeam(id)),
          onRemove: (id) => _edit((s) => s.removed(id)),
          canRemove: (entry) => entry.id != PlayMenu._starterId,
          canMove: (entry) =>
              !_setup.night || entry.driver == MatchSetup.botDriver,
        ),
      ],
      buttonAxis: Axis.horizontal,
      buttons: {
        if (_canAddHuman && _setup.hasRoomFor(MatchSetup.hostDriver))
          'ADD 2P': _addSecondPlayer,
        if (_setup.hasRoomFor(MatchSetup.botDriver)) 'ADD BOT': _addBot,
        if (_canStart) 'START': _start,
        'BACK': widget.onBack,
      },
    );
  }

  bool get _canStart => _survival ? _humans > 0 : _setup.canStart;

  void _start() => widget.onStart(_setup);

  void _stepMode(int step) => _edit((setup) =>
      setup.to(_modes[(_modes.indexOf(setup.mode) + step) % _modes.length]));

  void _addSecondPlayer() =>
      _edit((s) => s.added(MatchSetup.hostDriver, team: _survival ? 0 : null));

  void _addBot() =>
      _edit((s) => s.added(MatchSetup.botDriver, team: _survival ? 0 : null));

  void _edit(MatchSetup Function(MatchSetup) change) =>
      setState(() => _setup = change(_setup));
}
