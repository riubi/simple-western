import 'dart:math';

import 'package:flutter/material.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:simple_western/screens/widgets/roster_panel.dart';

/// The local game setup: every local game is put together here, the same
/// way the online host gathers its roster. A duel edits both teams freely;
/// a survival keeps only its own, the bandits come in waves.
class PlayMenu extends StatefulWidget {
  /// The slot the game is set up from; it can't be removed.
  static const _starterId = 0;

  final bool isTouchDevice;
  final GameAudio audio;
  final void Function(MatchSetup setup) onStartDuel;
  final void Function(int players) onStartSurvival;
  final VoidCallback onBack;

  const PlayMenu({
    required this.isTouchDevice,
    required this.audio,
    required this.onStartDuel,
    required this.onStartSurvival,
    required this.onBack,
    super.key,
  });

  @override
  State<PlayMenu> createState() => _PlayMenuState();
}

class _PlayMenuState extends State<PlayMenu> {
  bool _survival = false;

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
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TapText('< ', onTap: _toggleMode),
            GameText(_survival ? 'SURVIVAL' : 'DUEL', isTitle: true),
            TapText(' >', onTap: _toggleMode),
          ],
        ),
        const SizedBox(height: 16),
        if (_survival)
          const GameText('Bandits come in waves,\nharder every time.',
              fontSize: 14, align: TextAlign.center)
        else
          const GameText('Last team standing wins.', fontSize: 14),
        const SizedBox(height: 16),
        RosterPanel(
          roster: _setup.roster,
          myDriver: MatchSetup.hostDriver,
          localKeyHints: hints,
          teams: _survival ? const [0] : const [0, 1],
          onCycleFighter: _survival
              ? null
              : (id) => setState(() => _setup = _setup.cycledFighter(id)),
          onMoveTeam:
              _survival ? null : (id) => _edit((s) => s.movedToOtherTeam(id)),
          onRemove: (id) => _edit((s) => s.removed(id)),
          canRemove: (entry) => entry.id != PlayMenu._starterId,
        ),
      ],
      buttons: {
        if (_canAddHuman && (_survival || !_setup.isFull))
          'ADD 2P': _addSecondPlayer,
        if (!_survival && !_setup.isFull)
          'ADD BOT': () => _edit((s) => s.added(MatchSetup.botDriver)),
        if (_canStart) 'START': _start,
        'BACK': widget.onBack,
      },
    );
  }

  bool get _canStart => _survival ? _humans > 0 : _setup.canStart;

  void _start() {
    if (_survival) {
      widget.onStartSurvival(_humans);
    } else {
      widget.onStartDuel(_setup);
    }
  }

  void _toggleMode() => setState(() {
        _survival = !_survival;
        if (_survival) {
          _setup = MatchSetup(seed: _setup.seed, roster: [
            for (final entry in _setup.roster)
              if (entry.driver == MatchSetup.hostDriver)
                entry.copyWith(team: 0),
          ]);
        } else if (_setup.fightersIn(1) == 0) {
          _setup = _setup.added(MatchSetup.botDriver);
        }
      });

  void _addSecondPlayer() =>
      _edit((s) => s.added(MatchSetup.hostDriver, team: _survival ? 0 : null));

  void _edit(MatchSetup Function(MatchSetup) change) =>
      setState(() => _setup = change(_setup));
}
