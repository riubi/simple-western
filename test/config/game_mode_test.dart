import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/game_mode.dart';

void main() {
  test('solo modes are the duel with a bot and survival', () {
    expect(
      [
        for (final mode in GameMode.values)
          if (!mode.needsTwoPlayers) mode
      ],
      [GameMode.pve, GameMode.survival],
    );
  });

  test('survival comes alone and for two', () {
    expect(
      [
        for (final mode in GameMode.values)
          if (mode.isSurvival) mode
      ],
      [GameMode.survival, GameMode.survivalCoop],
    );
    expect(GameMode.survivalCoop.needsTwoPlayers, isTrue);
  });
}
