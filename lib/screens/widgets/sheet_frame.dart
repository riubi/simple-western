import 'package:flutter/material.dart';

/// One frame of a sprite sheet whose frames lie side by side, blown up
/// [scale] times with its pixels kept square and sharp: all of it, or only
/// the [crop] of it, in the frame's own pixels.
class SheetFrame extends StatelessWidget {
  /// The sheet's path under assets/images.
  final String sheet;
  final int frame;
  final Size frameSize;
  final double scale;
  final Rect? crop;

  const SheetFrame(
    this.sheet, {
    required this.frameSize,
    this.frame = 0,
    this.scale = 1,
    this.crop,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final shown = crop ?? Offset.zero & frameSize;
    return SizedBox(
      width: shown.width * scale,
      height: shown.height * scale,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: 0,
          minHeight: 0,
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: Transform.translate(
            offset: Offset(
              -(frame * frameSize.width + shown.left) * scale,
              -shown.top * scale,
            ),
            child: Image.asset(
              'assets/images/$sheet',
              scale: 1 / scale,
              alignment: Alignment.topLeft,
              filterQuality: FilterQuality.none,
              gaplessPlayback: true,
            ),
          ),
        ),
      ),
    );
  }
}
