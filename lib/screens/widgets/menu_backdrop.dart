import 'dart:math';

import 'package:flutter/material.dart';
import 'package:simple_western/config/setting.dart';
import 'package:simple_western/object/tumbleweed.dart';
import 'package:simple_western/scene/sky.dart';
import 'package:simple_western/screens/widgets/sheet_frame.dart';

/// The desert at sundown behind the menus while no match is on: the sky,
/// the setting sun, clouds drifting by, the mesas on the horizon and the
/// sand, with a tumbleweed rolling across now and then, behind a menu.
/// Drawn by Flutter from the match's own pictures, so it moves while the
/// game is paused.
class MenuBackdrop extends StatefulWidget {
  static const _images = 'assets/images';

  /// The sky's colour above its picture, which fades into it.
  static const _skyTop = Color(0xFF4A436F);
  static const _skyHeight = 604.0;
  static const _horizonHeight = 144.0;
  static const _sunSize = 202.0;

  /// Where the horizon is, as a share of the screen's height.
  static const _horizonAt = .6;

  /// The screen height one unit of the pictures is drawn a pixel high at;
  /// taller screens draw them bigger, by whole steps.
  static const _unitScreen = 420.0;

  /// The clouds: each picture, how high over the horizon and how fast, in
  /// units, and where it starts as a share of the way across.
  static const _clouds = [
    ('cloud1', 210.0, 14.0, .1),
    ('cloud3', 300.0, 9.0, .55),
    ('cloud5', 160.0, 20.0, .8),
    ('cloud2', 250.0, 12.0, .35),
  ];

  /// How long a tumbleweed takes to cross, and how long between them.
  static const _weedCrossing = 9.0;
  static const _weedCycle = 16.0;
  static const _weedHop = 8.0;
  static const _weedHopLength = 1.1;

  static const _vignette = Color(0x8C000000);

  /// The menu in front of it.
  final Widget child;

  const MenuBackdrop({required this.child, super.key});

  /// Whether the menu at [context] stands in front of the scenery.
  static bool isBehind(BuildContext context) =>
      context.findAncestorWidgetOfExactType<MenuBackdrop>() != null;

  @override
  State<MenuBackdrop> createState() => _MenuBackdropState();
}

class _MenuBackdropState extends State<MenuBackdrop>
    with SingleTickerProviderStateMixin {
  /// An hour of seconds, round and round.
  static const _loop = 3600;

  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: _loop),
  )..repeat();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          // On a layer of its own: the menu in front stays still while the
          // scenery moves.
          Positioned.fill(
            child: RepaintBoundary(
              child: LayoutBuilder(builder: (context, constraints) {
                final size = constraints.biggest;
                final unit = max(1.0,
                    (size.height / MenuBackdrop._unitScreen).roundToDouble());
                final horizon =
                    (size.height * MenuBackdrop._horizonAt).roundToDouble();
                return _scene(size, unit, horizon);
              }),
            ),
          ),
          widget.child,
        ],
      );

  /// The scenery, built once for a screen size; only the clouds and the
  /// tumbleweed are built again as they move.
  Widget _scene(Size size, double unit, double horizon) {
    final sunSize = MenuBackdrop._sunSize * unit;
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        const Positioned.fill(child: ColoredBox(color: MenuBackdrop._skyTop)),
        Positioned(
          left: 0,
          right: 0,
          top: horizon - MenuBackdrop._skyHeight * unit,
          height: MenuBackdrop._skyHeight * unit,
          child: _picture(Sky.skyAsset, unit, fit: BoxFit.fill),
        ),
        Positioned(
          left: size.width / 2 - sunSize / 2,
          top: horizon - Sky.sunHeight * unit - sunSize / 2,
          width: sunSize,
          height: sunSize,
          child: _picture(Sky.sunAsset, unit),
        ),
        _moving((seconds) => [
              for (final (name, height, speed, start) in MenuBackdrop._clouds)
                _cloud(size, unit, horizon, seconds,
                    name: name, height: height, speed: speed, start: start),
            ]),
        Positioned(
          left: 0,
          right: 0,
          top: horizon - MenuBackdrop._horizonHeight * unit,
          height: MenuBackdrop._horizonHeight * unit,
          child: _picture(Sky.horizonAsset, unit,
              repeat: ImageRepeat.repeatX, alignment: Alignment.bottomCenter),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: horizon,
          bottom: 0,
          child: _picture(Setting.desert.ground, unit,
              repeat: ImageRepeat.repeat, alignment: Alignment.topCenter),
        ),
        _moving((seconds) => [
              if (_tumbleweed(size, unit, horizon, seconds)
                  case final tumbleweed?)
                tumbleweed,
            ]),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 1.1,
                colors: [Color(0x00000000), MenuBackdrop._vignette],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// A layer of what [build] puts where it is so many seconds in, built
  /// again every frame and painted apart from the rest.
  Widget _moving(List<Widget> Function(double seconds) build) =>
      Positioned.fill(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _clock,
            builder: (context, _) =>
                Stack(children: build(_clock.value * _loop)),
          ),
        ),
      );

  /// A cloud drifting right, coming back in from the left once it is gone.
  Widget _cloud(Size size, double unit, double horizon, double seconds,
      {required String name,
      required double height,
      required double speed,
      required double start}) {
    // The widest cloud is under 250 units; this keeps every one off screen
    // between its passes.
    final span = size.width + 260 * unit;
    final x = (start * span + seconds * speed * unit) % span - 250 * unit;
    return Positioned(
      left: x.roundToDouble(),
      top: (horizon - height * unit).roundToDouble(),
      child: _picture('objects/$name.png', unit),
    );
  }

  /// The tumbleweed while one rolls across, bouncing and turning a quarter
  /// at a time; null between them.
  Widget? _tumbleweed(Size size, double unit, double horizon, double seconds) {
    final time = seconds % MenuBackdrop._weedCycle;
    if (time > MenuBackdrop._weedCrossing) {
      return null;
    }

    final side = Tumbleweed.frameSide * unit;
    final travel = time / MenuBackdrop._weedCrossing;
    final x = -side + travel * (size.width + side * 2);
    final hop =
        (time % MenuBackdrop._weedHopLength) / MenuBackdrop._weedHopLength;
    final lift = MenuBackdrop._weedHop * unit * 4 * hop * (1 - hop);
    final ground = horizon + (size.height - horizon) * .78;
    return Positioned(
      left: x.roundToDouble(),
      top: (ground - side - lift).roundToDouble(),
      child: SheetFrame(
        Tumbleweed.asset,
        frame: Tumbleweed.frameAfter(x / unit),
        frameSize: const Size.square(Tumbleweed.frameSide),
        scale: unit,
      ),
    );
  }

  /// A picture under assets/images drawn [unit] pixels to each of its own,
  /// its pixels kept square and sharp.
  static Widget _picture(String asset, double unit,
          {ImageRepeat repeat = ImageRepeat.noRepeat,
          BoxFit? fit,
          Alignment alignment = Alignment.topLeft}) =>
      Image.asset(
        '${MenuBackdrop._images}/$asset',
        scale: 1 / unit,
        repeat: repeat,
        fit: fit,
        alignment: alignment,
        filterQuality: FilterQuality.none,
        gaplessPlayback: true,
      );
}
