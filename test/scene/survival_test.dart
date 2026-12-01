import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/bot_skill.dart';
import 'package:simple_western/interface/hp_bar.dart';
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

  test('the boss comes every fifth wave', () {
    expect([
      for (var wave = 1; wave <= 15; wave++)
        if (Survival.isBossWave(wave)) wave
    ], [
      5,
      10,
      15
    ]);
  });

  test("the boss is its wave's first bandit, and only it", () {
    for (final wave in [5, 10]) {
      final size = Survival.waveSize(wave);
      expect(
        [
          for (var toCome = size; toCome > 0; toCome--)
            Survival.isBossNext(wave, toCome: toCome)
        ],
        [true, for (var i = 1; i < size; i++) false],
      );
    }
    expect(Survival.isBossNext(4, toCome: Survival.waveSize(4)), isFalse);
  });

  test(
      'the boss is tougher than four bandits, and more each time, up to a '
      'bar that still fits', () {
    final hps = [
      for (var wave = 5; wave <= 40; wave += 5) Survival.bossHp(wave)
    ];
    expect(hps.first, 12);
    for (var i = 1; i < hps.length; i++) {
      expect(hps[i], greaterThanOrEqualTo(hps[i - 1]));
    }
    expect(HpBar.widthFor(hps.last), lessThanOrEqualTo(HpBar.barWidth * 2.2));
  });

  test("a person's health bar keeps its width, a boss's grows", () {
    expect(HpBar.widthFor(3), HpBar.barWidth);
    expect(HpBar.widthFor(6), HpBar.barWidth);
    expect(HpBar.widthFor(Survival.bossHp(5)), greaterThan(HpBar.barWidth));
  });
}
