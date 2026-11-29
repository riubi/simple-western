import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/bot_skill.dart';
import 'package:simple_western/scene/survival.dart';

void main() {
  test('each wave has one bandit more than the last', () {
    expect([for (var wave = 1; wave <= 5; wave++) Survival.waveSize(wave)],
        [2, 3, 4, 5, 6]);
  });

  test('no more than four bandits are in the arena at once', () {
    expect([for (var wave = 1; wave <= 8; wave++) Survival.mostOnField(wave)],
        [2, 2, 3, 3, 4, 4, 4, 4]);
  });

  test('bandits think quicker each wave, down to the duel bot', () {
    final times = [
      for (var wave = 1; wave <= 10; wave++) Survival.reactionTime(wave)
    ];

    expect(times.first, closeTo(.6, 1e-9));
    for (var i = 1; i < times.length; i++) {
      expect(times[i], lessThanOrEqualTo(times[i - 1]));
    }
    expect(times.last, BotSkill.duelist.reactionTime);
  });
}
