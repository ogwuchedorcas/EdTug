import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

/// The rope scene. It only DRAWS. Riverpod owns the score and calls [setLead].
class TugGame extends FlameGame {
  late final _RopeScene _scene = _RopeScene(this);

  /// Where the two hands are on the rope, updated as the rope moves. The
  /// Rive boys (TugStage) listen to this and stand so their hands hold the
  /// rope at exactly these points.
  final ValueNotifier<TugHands> hands = ValueNotifier(TugHands.none);

  /// Draws the little round hand placeholders. TugStage turns them off
  /// once the Rive boys are on screen.
  bool showHandDots = true;

  @override
  Color backgroundColor() => const Color(0x00000000); // see-through

  @override
  Future<void> onLoad() async {
    add(_CenterLine());
    add(_scene);
  }

  /// [lead] = player one's score minus player two's. Positive pulls the flag
  /// toward Player 1, who is on the left.
  void setLead(num lead) => _scene.setLead(lead);
}

/// The two grip points on the rope, in the game's own pixels, plus the
/// game's size (so the boys can scale to it).
@immutable
class TugHands {
  final Offset left;
  final Offset right;
  final Size size;

  const TugHands(this.left, this.right, this.size);
  static const none = TugHands(Offset.zero, Offset.zero, Size.zero);

  // Changes under a quarter of a pixel don't count, so a resting rope
  // stops sending updates.
  static bool _near(double a, double b) => (a - b).abs() < 0.25;

  @override
  bool operator ==(Object other) =>
      other is TugHands &&
      _near(left.dx, other.left.dx) &&
      _near(left.dy, other.left.dy) &&
      _near(right.dx, other.right.dx) &&
      _near(right.dy, other.right.dy) &&
      size == other.size;

  // Rounded like ==, so equal values share a hash.
  @override
  int get hashCode => Object.hash(
    (left.dx * 4).round(),
    (left.dy * 4).round(),
    (right.dx * 4).round(),
    (right.dy * 4).round(),
    size,
  );
}

/// A component that always matches the size of the game.
abstract class _FullSize extends PositionComponent {
  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    this.size = size;
  }
}

class _CenterLine extends _FullSize {
  final _paint = Paint()
    ..color = const Color(0x8AFFFFFF)
    ..strokeWidth = 2;

  @override
  void render(Canvas canvas) {
    final x = size.x / 2;
    for (var y = 0.0; y < size.y; y += 10) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 5), _paint);
    }
  }
}

/// Smoothly maps any number to -1..1: small leads move the rope a lot, big
/// leads move it less and less, and it never quite reaches the end.
double _soft(double x) {
  final e = exp(2 * x.clamp(-20.0, 20.0));
  return (e - 1) / (e + 1);
}

/// A value that chases a target like a spring: it accelerates toward it,
/// overshoots, and settles. Lower [damping] means more wobble.
class _Spring {
  _Spring({this.stiffness = 60, this.damping = 9});

  final double stiffness;
  final double damping;

  double value = 0;
  double velocity = 0;
  double target = 0;

  void update(double dt) {
    final step = min(dt, 1 / 30); // a long frame must not blow up the maths
    final acceleration = stiffness * (target - value) - damping * velocity;
    velocity += acceleration * step;
    value += velocity * step;
  }
}

/// A short length of spare rope hanging from a hand. Its top bead is held by
/// the hand, and the rest swing under gravity like a real hanging rope.
class _HangingRope {
  static const beadCount = 7;
  static const segment = 10.0; // 6 sticks of 10px: the rope hangs about 60px
  static const gravity = 900.0; // px/s^2
  static const damping = 0.97; // lower = settles faster
  static const iterations = 8;

  static const _step = 1 / 60; // physics always runs in equal slices

  final List<Vector2> points = []; // where each bead is
  final List<Vector2> _prev = []; // where it was one step ago
  double _leftover = 0; // time not yet simulated

  /// Hang the rope straight down from the hand.
  void reset(Vector2 hand) {
    points.clear();
    _prev.clear();
    for (var i = 0; i < beadCount; i++) {
      points.add(Vector2(hand.x, hand.y + i * segment));
      _prev.add(Vector2(hand.x, hand.y + i * segment));
    }
  }

  void update(double dt, Vector2 hand) {
    if (points.isEmpty) return;
    _leftover += min(dt, 0.1);
    while (_leftover >= _step) {
      _simulate(hand);
      _leftover -= _step;
    }
  }

  void _simulate(Vector2 hand) {
    // 1. Move every bead except the top one: keep its speed, add gravity.
    for (var i = 1; i < beadCount; i++) {
      final p = points[i];
      final q = _prev[i];
      final vx = (p.x - q.x) * damping;
      final vy = (p.y - q.y) * damping;
      q.setFrom(p);
      p.x += vx;
      p.y += vy + gravity * _step * _step;
    }
    // 2. Hold the top bead in the hand and pull the sticks back to length.
    for (var k = 0; k < iterations; k++) {
      points[0].setFrom(hand);
      for (var i = 0; i < beadCount - 1; i++) {
        _fixStick(i, i + 1);
      }
    }
    points[0].setFrom(hand);
    _prev[0].setFrom(hand);
  }

  void _fixStick(int a, int b) {
    final pa = points[a];
    final pb = points[b];
    final dx = pb.x - pa.x;
    final dy = pb.y - pa.y;
    final dist = sqrt(dx * dx + dy * dy);
    if (dist <= segment) return; // a rope only resists being stretched

    final diff = (dist - segment) / dist;
    final wa = a == 0 ? 0.0 : 0.5; // bead 0 is held by the hand
    final wb = a == 0 ? 1.0 : 0.5;
    pa.x += dx * diff * wa;
    pa.y += dy * diff * wa;
    pb.x -= dx * diff * wb;
    pb.y -= dy * diff * wb;
  }
}

/// A smooth curve through a list of points.
Path _pathThrough(List<Vector2> pts) {
  final path = Path()..moveTo(pts.first.x, pts.first.y);
  for (var i = 1; i < pts.length - 1; i++) {
    final midX = (pts[i].x + pts[i + 1].x) / 2;
    final midY = (pts[i].y + pts[i + 1].y) / 2;
    path.quadraticBezierTo(pts[i].x, pts[i].y, midX, midY);
  }
  path.lineTo(pts.last.x, pts.last.y);
  return path;
}

class _RopeScene extends _FullSize {
  _RopeScene(this.game);
  final TugGame game;

  /// The lead at which the rope is about 76% of the way across.
  /// Bigger = each point moves the rope less.
  static const pullScale = 8.0;

  /// How hard each point jerks the hands, on top of the spring.
  static const kick = 7.0;

  static const handHalfFraction = 0.24; // half the gap between the hands
  static const edgeMargin = 14.0; // the hands stay this far from the edges

  final _spring = _Spring();
  final _leftTail = _HangingRope();
  final _rightTail = _HangingRope();
  final _leftHand = Vector2.zero();
  final _rightHand = Vector2.zero();

  final _ropePaint = Paint()
    ..color = const Color(0xFF8B5E3C)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 7
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _ropeHighlight = Paint()
    ..color = const Color(0xFFC18A5A)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final _handPaint = Paint()..color = const Color(0xFFFFD7A8);
  final _flagPaint = Paint()..color = const Color(0xFFE53935);

  double get _handHalf => size.x * handHalfFraction;
  double get _travel => max(0.0, size.x / 2 - _handHalf - edgeMargin);

  void _placeHands() {
    final cx = size.x / 2 + _spring.value * _travel;
    final y = size.y * 0.5;
    _leftHand.setValues(cx - _handHalf, y);
    _rightHand.setValues(cx + _handHalf, y);
    // Tell the boys (only notifies when the hands really moved).
    game.hands.value = TugHands(
      Offset(_leftHand.x, _leftHand.y),
      Offset(_rightHand.x, _rightHand.y),
      Size(size.x, size.y),
    );
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _placeHands();
    _leftTail.reset(_leftHand);
    _rightTail.reset(_rightHand);
  }

  void setLead(num lead) {
    // Player 1 is on the LEFT, so leading pulls the hands left (negative).
    final newTarget = -_soft(lead.toDouble() / pullScale);
    _spring.velocity += (newTarget - _spring.target) * kick;
    _spring.target = newTarget;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _spring.update(dt);
    _placeHands();
    _leftTail.update(dt, _leftHand);
    _rightTail.update(dt, _rightHand);
  }

  @override
  void render(Canvas canvas) {
    if (_leftTail.points.isEmpty) return;

    // Spare rope hanging from each hand.
    for (final tail in [_leftTail.points, _rightTail.points]) {
      final path = _pathThrough(tail);
      canvas.drawPath(path, _ropePaint);
      canvas.drawPath(path, _ropeHighlight);
    }

    // The straight rope between the hands.
    final a = Offset(_leftHand.x, _leftHand.y);
    final b = Offset(_rightHand.x, _rightHand.y);
    canvas.drawLine(a, b, _ropePaint);
    canvas.drawLine(a, b, _ropeHighlight);

    // Hand placeholders, until the Rive boys are holding the rope.
    if (game.showHandDots) {
      canvas.drawCircle(a, 8, _handPaint);
      canvas.drawCircle(b, 8, _handPaint);
    }

    // The flag hangs from the middle of the rope.
    final mid = (a + b) / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(mid.dx - 9, mid.dy - 2, 18, 26),
        const Radius.circular(3),
      ),
      _flagPaint,
    );
  }
}
