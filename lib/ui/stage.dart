import 'dart:math';

import 'package:flutter/widgets.dart';

/// The game is laid out for the Galaxy S8 in landscape, 846 by 411 logical pixels. On any other screen the layout keeps
/// those proportions: it is laid out at a size with the same shortest fit and scaled to fill the screen.
class Stage extends StatelessWidget {
  const Stage({super.key, required this.child});

  static const designWidth = 846.0;
  static const designHeight = 411.0;

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = min(constraints.maxWidth / designWidth, constraints.maxHeight / designHeight);
      final media = MediaQuery.of(context);
      // The full screen size, or a FittedBox under loose constraints keeps its child's size and does not scale it.
      return SizedBox.fromSize(
        size: constraints.biggest,
        child: FittedBox(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: constraints.maxWidth / scale,
            height: constraints.maxHeight / scale,
            // Raster content such as the owl draws at the scaled size, so it stays sharp.
            child: MediaQuery(
              data: media.copyWith(devicePixelRatio: media.devicePixelRatio * scale),
              child: child,
            ),
          ),
        ),
      );
    },
  );
}
