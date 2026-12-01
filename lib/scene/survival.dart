import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/config/bot_skill.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/bot.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/entity/player_animation.dart';
import 'package:simple_western/interface/game_text_style.dart';
import 'package:simple_western/interface/wave_score.dart';
import 'package:simple_western/online/net_sync.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/online_session.dart';
import 'package:simple_western/scene/match.dart';

/// Bandits coming at the players in waves, each bigger and quicker than the
/// last, until the players fall. Between waves the players get their breath
/// back: some health and a full clip.
///
/// Added to a [Match], it brings the bandits into its arena, and shows the
/// wave and the bandits down in a [WaveScore].
///
/// Online, only the host runs the waves: it streams its bandits like any
/// player it drives, tells the guests when one comes in ([SpawnMessage]) and
/// how the score stands ([WaveMessage]). A guest's survival only shows the
/// score and breathes with the host's.
class Survival extends Component with ParentIsA<Match> {
  /// How long before the first wave, and between a wave's last bandit
  /// falling and the next wave coming. The next wave is announced
  /// [_healDelay] after the last fall, as the players get their breath back.
  static const _firstWaveDelay = 1.5;
  static const _breather = 3.0;
  static const _healDelay = 1.0;
  static const _heal = 2;

  /// Bandits come one after another, at least [_spawnGap] seconds apart. Dust
  /// rises where one comes in [_warning] seconds before it does, so nobody
  /// is shot from nowhere.
  static const _spawnGap = 1.2;
  static const _warning = .8;

  static const _banditHp = 3;
  static const _bandits = [Fighter.bandit, Fighter.ranger];

  /// The bandits fight as the right team, against the players' left one.
  static const banditTeam = Team.right;

  /// How long the first wave's bandits take to think again, and how much
  /// quicker each next wave's are.
  static const _firstReactionTime = .6;
  static const _reactionStep = .05;

  /// Until this wave all the bandits come from the right; after it, some
  /// come from the left too, and may shoot each other in the crossfire.
  static const _wavesFromRight = 5;
  static const _fromLeftChance = .35;

  /// Every this many waves the broken cover is put back.
  static const _restoreEvery = 5;

  /// Where the number of the coming wave pops up, how big, how fast it
  /// grows to its size and how long it stays.
  static const _bannerHeight = 110.0;
  static const _bannerFontSize = 32.0;
  static const _bannerStartScale = .6;
  static const _bannerGrowTime = .25;
  static const _bannerTime = 1.6;

  /// The bandit ids start past any roster id, so the gameplay messages tag
  /// a bandit like they tag a player.
  static const _firstBanditId = 1000;

  final Set<Player> _players;

  /// The fighters this device drives: only their owners heal them.
  final List<Player> _localPlayers;

  /// Null offline, where the one device is the host.
  final OnlineSession? _session;

  final Random _random = Random();
  int _nextBanditId = _firstBanditId;

  /// The wave coming or being fought, and how many of them are cleared.
  int _wave = 0;
  int _wavesCleared = 0;
  int _kills = 0;

  /// Bandits of this wave still to come, and those coming in or fighting.
  int _toCome = 0;
  int _onField = 0;
  double _nextSpawnIn = 0;
  bool _isFighting = false;

  final WaveScore _score = WaveScore();

  /// Waves come for [players], the left team of the match.
  Survival(Set<Player> players,
      {OnlineSession? session, List<Player>? localPlayers})
      : _players = players,
        _session = session,
        _localPlayers = localPlayers ?? players.toList();

  int get wave => _wave;
  int get kills => _kills;

  bool get _isHost => _session?.isHost ?? true;

  /// How many bandits a [wave] has in all.
  static int waveSize(int wave) => wave + 1;

  /// The most bandits of a [wave] in the arena at once: more would only
  /// crowd one row.
  static int mostOnField(int wave) => wave <= 2
      ? 2
      : wave <= 4
          ? 3
          : 4;

  /// How long the bandits of a [wave] take to think again: slow at first,
  /// as quick as the bot in a duel from the seventh wave.
  static double reactionTime(int wave) => max(BotSkill.duelist.reactionTime,
      _firstReactionTime - _reactionStep * (wave - 1));

  @override
  Future<void> onLoad() async {
    // The bandits come in mid-fight: their shadows are baked now, so the
    // first of each kind doesn't hold up the fight.
    for (final fighter in _bandits) {
      await PlayerAnimation.prepareShadows(
          parent.game.images, PlayerAnimationSet.of(fighter, team: banditTeam));
    }

    // On the screen rather than in the match, so it stays put and clear of
    // the street, whatever the size of the screen.
    await parent.game.add(_score);
    _showScore();

    // A guest's waves come with the host's messages.
    if (_isHost) {
      _announceNextWave();
      _after(_firstWaveDelay, _startWave);
    }

    await super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);

    if (!_isFighting || _players.every((player) => player.eliminated)) {
      return;
    }

    _nextSpawnIn -= dt;
    if (_toCome > 0 && _onField < mostOnField(_wave) && _nextSpawnIn <= 0) {
      _sendBandit();
      _nextSpawnIn = _spawnGap;
    }
  }

  @override
  void onRemove() {
    _score.removeFromParent();
    super.onRemove();
  }

  void _startWave() {
    _wave++;
    _toCome = waveSize(_wave);
    _nextSpawnIn = 0;
    _isFighting = true;
    _showScore();
  }

  /// Raises dust where the next bandit comes in, just past a wall where the
  /// setting lets people in, and brings it in a moment later.
  void _sendBandit() {
    _toCome--;
    _onField++;

    final arena = Match.battleSize;
    final fromLeft =
        _wave > _wavesFromRight && _random.nextDouble() < _fromLeftChance;
    final width = Player.standingSize.x;
    final height = Player.standingSize.y;
    final (top, bottom) = parent.battle.map.setting.entry;
    final at = Vector2(
      fromLeft ? -width : arena.x,
      (top + _random.nextDouble() * (bottom - top - height)).roundToDouble(),
    );

    parent.battle.add(PixelEffects.dust(
      Vector2(fromLeft ? 0 : arena.x, at.y + height),
      // In front of the bandit, which sorts by its feet.
      priority: Prioritized.atGround(at.y + height) + 1,
      count: 8,
      spread: 6,
    ));
    _after(_warning, () => _bringIn(at));
  }

  void _bringIn(Vector2 at) {
    final fighter = _bandits[_random.nextInt(_bandits.length)];
    final bandit = Bot(
      PlayerAnimationSet.of(fighter, team: banditTeam),
      targets: _players,
      // Slow to think, the bandits would walk up and down past the
      // players' line; they stop on it instead.
      skill: BotSkill(
          reactionTime: reactionTime(_wave), hp: _banditHp, stopsOnLine: true),
    );
    bandit.addEliminationListener(() => _onBanditDown(bandit));

    // Online, the guests meet the bandit as a figure its snapshots drive.
    final session = _session;
    if (session != null) {
      final id = _nextBanditId++;
      bandit.add(NetReporter(bandit, id, session.send));
      session.send(OnlineMessage.encodeSpawn(id, fighter, at.x, at.y));
    }

    parent.bringIn(bandit, at);
  }

  void _onBanditDown(Bot bandit) {
    _kills++;
    _onField--;
    _showScore();
    _session?.send(OnlineMessage.encodeWave(_wave, _kills));
    parent.battle.clearAway(bandit);

    if (_toCome == 0 && _onField == 0) {
      _clearWave();
    }
  }

  void _clearWave() {
    _isFighting = false;
    if (_players.every((player) => player.eliminated)) {
      return;
    }

    _wavesCleared++;
    parent.slowDown();
    _after(_healDelay, () {
      if (_wavesCleared % _restoreEvery == 0) {
        parent.battle.restoreCover();
      }
      _breathe();
      _announceNextWave();
    });
    _after(_breather, _startWave);
  }

  /// Guest only: takes the host's score. A wave past the current one was
  /// just announced: the banner pops up and the players breathe.
  void applyWave(WaveMessage message) {
    if (_isHost) {
      return;
    }

    if (message.wave > _wave) {
      _wave = message.wave;
      _announceWave(message.wave);
      _breathe();
    }
    _kills = message.kills;
    _showScore();
  }

  /// Between waves: the players here get some health and a full clip back,
  /// and crows come down on the quiet street, after any cover is back up.
  void _breathe() {
    for (final player in _localPlayers) {
      player.heal(_heal);
      player.gun.refill();
    }
    parent.battle.landCrows();
  }

  void _showScore() => _score.show(wave: max(_wave, 1), kills: _kills);

  /// Announces the wave about to come, here and on the guests' screens. The
  /// counter bumps with the banner, so every screen counts alike.
  void _announceNextWave() {
    _session?.send(OnlineMessage.encodeWave(_wave + 1, _kills));
    _score.show(wave: _wave + 1, kills: _kills);
    _announceWave(_wave + 1);
  }

  /// Pops up the number of the wave about to come in the middle of the
  /// arena.
  void _announceWave(int wave) {
    final banner = TextComponent(
      text: 'WAVE $wave',
      anchor: Anchor.center,
      position: Vector2(0, Match.battlePosition.y + _bannerHeight),
      scale: Vector2.all(_bannerStartScale),
      textRenderer: TextPaint(
        style: GameTextStyle.build(
            isTitle: true, fontSize: _bannerFontSize, height: 1),
      ),
    );
    banner.addAll([
      ScaleEffect.to(
          Vector2.all(1), EffectController(duration: _bannerGrowTime)),
      RemoveEffect(delay: _bannerTime),
    ]);
    add(banner);
  }

  /// Calls [action] in [seconds], unless the match is left before: the timer
  /// pauses with the game and goes with the match.
  void _after(double seconds, void Function() action) => add(TimerComponent(
        period: seconds,
        removeOnFinish: true,
        onTick: action,
      ));
}
