import 'package:flutter/material.dart';
import 'package:simple_western/screens/widgets/skip_on_input.dart';

class SplashScreen extends StatelessWidget {
  static const _logoAsset = 'assets/images/ui/logo.png';

  final VoidCallback onDismiss;
  final bool isTouchDevice;

  const SplashScreen({
    required this.onDismiss,
    required this.isTouchDevice,
    super.key,
  });

  @override
  Widget build(BuildContext context) => SkipOnInput(
        onSkip: onDismiss,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(_logoAsset, width: 650, height: 96),
                  const SizedBox(height: 50),
                  ContinuePrompt(isTouchDevice: isTouchDevice),
                ],
              ),
            ),
          ),
        ),
      );
}
