import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/behavioral/shadowable.dart';
import 'package:simple_western/behavioral/skittish.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/bullet.dart';

enum _Gait { tied, uneasy, rearing, bolting, gone, returning }

/// The horse's poses, in the order of its sheet's frames.
enum _Pose { stand, stamp, rear, gallop1, gallop2, gallop3, gallop4 }

/// A saddled horse tied up by the street, past the arena's wall. Gunfire
/// makes it uneasy: it stamps for as long as bullets fly. A bullet flying
/// close or a blast anywhere is too much: it rears, tears loose and
/// gallops off down the street, away from the arena, out of sight. Between
/// survival waves, when the street goes quiet, it comes back and stands
/// where it was tied. Only for the eye, so each screen has its own.
///
/// Its position is the top-left of its frame; its hooves are on the
/// frame's bottom row.
class Horse extends PositionComponent
    with Prioritized, Shadowable, HasVisibility, Skittish {
  static const _asset = 'objects/horse.png';

  /// A frame of the sheet and how big it is drawn: the art's pixels are 4
  /// PNG pixels, drawn at half size, like the other props'.
  static final frameSize = Vector2(96, 88);
  static final drawnSize = frameSize / 2;
  static final poses = _Pose.values.length;

  /// How far above where a prop of `CommonObjectAsset.horse`'s hitbox has
  /// its top the frame has its own, so the standing horse stands where the
  /// still one did.
  static const _rise = 13.0;

  /// The part of the frame the horse's body fills, standing: what a bullet
  /// has to come near.
  static const _body = Rect.fromLTWH(0, 12, 44, 32);

  /// How near a bullet has to fly to make it bolt.
  static const _boltDistance = 70.0;

  /// How long it stays uneasy after the last bullet it saw, and how long it
  /// holds each foot while it stamps.
  static const _uneasyTime = .8;
  static const _stampTime = .16;

  /// How long it rears before it bolts.
  static const _rearTime = .45;

  /// Bolting: how fast it sets off, how fast it gets at most, how quickly,
  /// and how far it runs before it is out of sight on any screen.
  static const _startSpeed = 90.0;
  static const _topSpeed = 280.0;
  static const _speedUp = 360.0;
  static const _runDistance = 900.0;

  /// How long it stays away, once out of sight, after the last shot or
  /// bang, before it comes back by itself.
  static const quietTime = 8.0;

  /// Coming back: from how far, how fast, and how long each step of its
  /// canter takes; at a gallop, each step takes this long at top speed.
  static const _returnFrom = 600.0;
  static const _returnSpeed = 150.0;
  static const _canterStep = .1;
  static const _gallopStep = .06;

  static const _gallop = [
    _Pose.gallop1,
    _Pose.gallop2,
    _Pose.gallop3,
    _Pose.gallop4,
  ];

  /// Where it stands tied.
  final Vector2 _home;

  /// 1 when it runs off to the right, away from an arena on its left, and
  /// -1 when it runs off to the left.
  final double _away;

  _Gait _gait = _Gait.tied;
  double _left = 0;
  double _quietFor = 0;
  double _speed = 0;
  double _step = 0;

  /// Whether it comes back as soon as it is out of sight, as the street
  /// went quiet while it was still running.
  bool _comeBackWhenGone = false;

  /// 1 when it faces right, -1 when left, as it stands tied.
  double _facing = -1;
  _Pose _pose = _Pose.stand;

  late final List<List<Sprite>> _sprites;
  late final SpriteComponent _horse;

  /// A horse tied where a prop of `CommonObjectAsset.horse`'s hitbox has
  /// its top-left at [tied], facing left, which runs off to the left if
  /// [runsLeft], and else to the right.
  Horse(Vector2 tied, {required bool runsLeft})
      : _home = tied - Vector2(0, _rise),
        _away = runsLeft ? -1 : 1,
        super(position: tied - Vector2(0, _rise), size: drawnSize);

  /// Whether it is out of sight, run off.
  bool get isGone => _gait == _Gait.gone;

  /// Whether it stands where it was tied, calm or not.
  bool get isTied => _gait == _Gait.tied || _gait == _Gait.uneasy;

  @override
  ShadowCaster? get shadowCaster => (
        sprite: _horse.sprite!,
        over: null,
        position: _horse.position,
        size: _horse.size
      );

  @override
  Future<void> onLoad() async {
    final image = await Flame.images.load(_asset);
    final sheet = SpriteSheet(image: image, srcSize: frameSize);
    // The first row faces left, the second right.
    _sprites = [
      for (var row = 0; row < 2; row++)
        [for (final pose in _Pose.values) sheet.getSprite(row, pose.index)],
    ];
    Shadowable.prepare(image, frameSize, drawnSize);
    _horse = SpriteComponent(sprite: _spriteOf(_pose), size: drawnSize);
    await add(_horse);
    await super.onLoad();
  }

  /// A bang anywhere about makes the horse bolt, whichever way it came
  /// from: away from the arena.
  @override
  void startle(Vector2 from) => bolt();

  /// Makes the horse rear and bolt, unless it is off already.
  void bolt() {
    _quietFor = 0;
    if (_gait == _Gait.rearing ||
        _gait == _Gait.bolting ||
        _gait == _Gait.gone) {
      return;
    }

    _gait = _Gait.rearing;
    _left = _rearTime;
    _face(_away);
    _show(_Pose.rear);
    _kickUpDust(count: 6);
  }

  /// Brings the horse back to where it was tied, once it ran off.
  void comeBack() {
    switch (_gait) {
      case _Gait.gone:
        _gait = _Gait.returning;
        _quietFor = 0;
        isVisible = true;
        position.setFrom(_home + Vector2(_away * _returnFrom, 0));
        _face(-_away);
        _step = 0;
      case _Gait.rearing || _Gait.bolting:
        _comeBackWhenGone = true;
      default:
    }
  }

  @override
  void update(double dt) {
    switch (_gait) {
      case _Gait.tied:
        _listen();
      case _Gait.uneasy:
        _stamp(dt);
        _listen();
      case _Gait.rearing:
        _left -= dt;
        if (_left <= 0) {
          _gait = _Gait.bolting;
          _speed = _startSpeed;
          _step = 0;
          _kickUpDust(count: 8);
        }
      case _Gait.bolting:
        _runOff(dt);
      case _Gait.gone:
        _waitForQuiet(dt);
      case _Gait.returning:
        _return(dt);
    }

    super.update(dt);
  }

  /// Bolts at a bullet flying close, and grows uneasy at any other.
  void _listen() {
    final near = _bodyRect;
    var gunfire = false;
    for (final bullet in parent!.children.query<Bullet>()) {
      if (near.distanceTo(bullet.position.toOffset()) < _boltDistance) {
        bolt();
        return;
      }
      gunfire = true;
    }

    if (gunfire) {
      if (_gait == _Gait.tied) {
        _gait = _Gait.uneasy;
        _step = 0;
      }
      _left = _uneasyTime;
    }
  }

  /// Out of sight, comes back once nobody has shot for [quietTime].
  void _waitForQuiet(double dt) {
    if (parent!.children.query<Bullet>().isNotEmpty) {
      _quietFor = 0;
      return;
    }
    _quietFor += dt;
    if (_quietFor >= quietTime) {
      comeBack();
    }
  }

  /// Stamps one foot and the other, and calms down once the shooting
  /// stops.
  void _stamp(double dt) {
    _left -= dt;
    if (_left <= 0) {
      _gait = _Gait.tied;
      _show(_Pose.stand);
      return;
    }
    _step += dt / _stampTime;
    _show(_step.floor().isEven ? _Pose.stamp : _Pose.stand);
  }

  void _runOff(double dt) {
    _speed = min(_topSpeed, _speed + _speedUp * dt);
    position.x += _away * _speed * dt;
    _gallopOn(dt, _gallopStep * _topSpeed / _speed);

    if ((position.x - _home.x).abs() > _runDistance) {
      _gait = _Gait.gone;
      isVisible = false;
      if (_comeBackWhenGone) {
        _comeBackWhenGone = false;
        comeBack();
      }
    }
  }

  void _return(double dt) {
    final left = (_home.x - position.x).abs();
    final step = min(left, _returnSpeed * dt);
    position.x -= _away * step;
    _gallopOn(dt, _canterStep);

    if (left - step <= 0) {
      position.setFrom(_home);
      _gait = _Gait.tied;
      _face(-1);
      _show(_Pose.stand);
      _kickUpDust(count: 4);
    }
  }

  /// Moves the legs on a step every [stepTime] seconds.
  void _gallopOn(double dt, double stepTime) {
    _step += dt / stepTime;
    _show(_gallop[_step.floor() % _gallop.length]);
  }

  Rect get _bodyRect => _body.shift(position.toOffset());

  void _face(double facing) {
    _facing = facing;
    _horse.sprite = _spriteOf(_pose);
  }

  void _show(_Pose pose) {
    if (_pose == pose) {
      return;
    }
    _pose = pose;
    _horse.sprite = _spriteOf(pose);
  }

  Sprite _spriteOf(_Pose pose) => _sprites[_facing < 0 ? 0 : 1][pose.index];

  void _kickUpDust({required int count}) => parent?.add(PixelEffects.dust(
        Vector2(position.x + size.x / 2, position.y + size.y),
        priority: priority + 1,
        count: count,
        spread: 12,
      ));
}
