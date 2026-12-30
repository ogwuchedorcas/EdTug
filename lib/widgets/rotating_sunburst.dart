import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// The result screen's sunburst: 18 soft white rays turning slowly.
///
/// The rays are painted with a few lines of code instead of a huge SVG
/// picture, and sit on their own layer (RepaintBoundary), so each frame
/// only these 18 triangles are redrawn — nothing else on the screen.
/// The rays come from the middle of the widget that has the key [centreOn]
/// (Tugsy). Without one, the centre matches the rays in the Welcome
/// background: point (220, 235) of the 440 x 956 design, placed the same way
/// the background picture is (filling the screen, pinned to the top).
class RotatingSunburst extends StatefulWidget {
  final Duration turn; // time for one full turn
  final GlobalKey? centreOn;

  const RotatingSunburst({
    super.key,
    this.turn = const Duration(seconds: 60),
    this.centreOn,
  });

  @override
  State<RotatingSunburst> createState() => _RotatingSunburstState();
}

class _RotatingSunburstState extends State<RotatingSunburst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.turn,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // With animations off, the rays stay still.
    if (!AppMotion.reduced(context)) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The middle of [RotatingSunburst.centreOn], measured from our own corner.
  Offset? _centre() {
    final target = widget.centreOn?.currentContext?.findRenderObject();
    final me = context.findRenderObject();
    if (target is! RenderBox || !target.hasSize || me is! RenderBox) {
      return null;
    }
    return me.globalToLocal(
      target.localToGlobal(target.size.center(Offset.zero)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _SunburstPainter(_controller, _centre),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _SunburstPainter extends CustomPainter {
  final Animation<double> turn;
  final Offset? Function() findCentre; // asked on each repaint
  _SunburstPainter(this.turn, this.findCentre)
    : super(repaint: turn); // repaint on each tick

  static const _design = Size(440, 956);
  static const _designCentre = Offset(220, 235);
  static const _rays = 18;
  static const _rayWidth = math.pi / 18; // 10°, with a 10° gap between rays

  static final _paint = Paint()..color = const Color(0x33FFFFFF); // white 20%

  @override
  void paint(Canvas canvas, Size size) {
    final centre = findCentre() ?? _welcomeCentre(size);
    // Long enough to reach past every corner of the screen.
    final r = size.longestSide * 2;
    final start = turn.value * 2 * math.pi;

    final path = Path();
    for (var i = 0; i < _rays; i++) {
      final a = start + i * 2 * _rayWidth;
      path
        ..moveTo(centre.dx, centre.dy)
        ..lineTo(centre.dx + r * math.cos(a), centre.dy + r * math.sin(a))
        ..lineTo(
          centre.dx + r * math.cos(a + _rayWidth),
          centre.dy + r * math.sin(a + _rayWidth),
        )
        ..close();
    }
    canvas.drawPath(path, _paint);
  }

  /// Same placement as the background picture (BoxFit.cover, top centre).
  static Offset _welcomeCentre(Size size) {
    final scale = math.max(
      size.width / _design.width,
      size.height / _design.height,
    );
    final dx = (size.width - _design.width * scale) / 2;
    return Offset(dx + _designCentre.dx * scale, _designCentre.dy * scale);
  }

  @override
  bool shouldRepaint(_SunburstPainter old) => old.turn != turn;
}
