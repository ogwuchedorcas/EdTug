import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The match background's stage light: three see-through circles behind the
/// tug scene, lighter towards the middle.
///
/// Fills the screen, behind everything else. The circles sit on the middle of
/// the widget that has the key [centreOn] (the tug scene) and grow with the
/// screen: a phone held sideways sizes them by its height, an upright one by
/// its width. The outer ones may run off the edges.
class StageGlow extends StatelessWidget {
  final GlobalKey centreOn;
  const StageGlow({super.key, required this.centreOn});

  @override
  Widget build(BuildContext context) {
    // No RepaintBoundary here: the glow must be drawn again, in its new
    // place, whenever the layout around the tug scene changes.
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(painter: _StageGlowPainter(context, centreOn)),
      ),
    );
  }
}

class _StageGlowPainter extends CustomPainter {
  final BuildContext context;
  final GlobalKey centreOn;
  _StageGlowPainter(this.context, this.centreOn);

  /// Each circle's width, as a share of the screen's shorter side.
  static const _widths = [1.5, 1.15, 0.8];

  static final _paint = Paint()..color = AppColors.stageGlow;

  Offset _centre(Size size) {
    final me = context.findRenderObject();
    final scene = centreOn.currentContext?.findRenderObject();
    if (me is! RenderBox || scene is! RenderBox || !scene.hasSize) {
      return size.center(Offset.zero);
    }
    return me.globalToLocal(
      scene.localToGlobal(scene.size.center(Offset.zero)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final centre = _centre(size);
    for (final width in _widths) {
      canvas.drawCircle(centre, size.shortestSide * width / 2, _paint);
    }
  }

  @override
  bool shouldRepaint(_StageGlowPainter old) => old.centreOn != centreOn;
}
