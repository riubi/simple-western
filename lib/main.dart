import 'package:flame/game.dart';
import 'package:flame_splash_screen/flame_splash_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/screens/rotate_device_hint.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    // Native phone and tablet builds play in landscape; desktops ignore this.
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  final app = GameApp();
  final game = GameWidget(game: app, focusNode: app.focusNode);

  runApp(MaterialApp(
    title: 'Simple Western - 2D Pixel Shooter.',
    home: Scaffold(
      body: FlameSplashScreen(
        theme: FlameSplashTheme.dark,
        onFinish: (context) => Navigator.pushReplacement<void, void>(
          context,
          MaterialPageRoute(
            builder: (context) => RotateDeviceHint(child: game),
          ),
        ),
      ),
    ),
    theme: ThemeData.dark(),
    debugShowCheckedModeBanner: false,
  ));
}
