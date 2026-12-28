import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// Makes [child] arrive when it first appears: it fades in while sliding
/// from [from] (a fraction of its own size) and, if [scaleFrom] isn't 1,
/// growing to full size. Give neighbours rising [delay]s for a staggered
/// "one after another" entrance. Plays once; with animations turned off in
/// the phone's settings, the child just appears.
class Entrance extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Offset from; // (0, 0.15) = starts 15% of its height lower
  final double scaleFrom; // 1 = no growing
  final Curve curve;
  final Duration duration;

  const Entrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.from = const Offset(0, 0.15),
    this.scaleFrom = 1,
    this.curve = AppMotion.enter,
    this.duration = AppMotion.medium,
  });

  /// A "pop": grows from small with a little overshoot, no sliding.
  const Entrance.pop({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.scaleFrom = 0.6,
    this.duration = AppMotion.medium,
  }) : from = Offset.zero,
       curve = AppMotion.pop;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  // Opacity must stay within 0..1, so it uses a curve without overshoot;
  // the size can overshoot for the "pop".
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enter,
  );
  late final Animation<double> _move = CurvedAnimation(
    parent: _controller,
    curve: widget.curve,
  );
  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return; // play once
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
    } else if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget child = widget.child;
    if (widget.scaleFrom != 1) {
      child = ScaleTransition(
        scale: Tween(begin: widget.scaleFrom, end: 1.0).animate(_move),
        child: child,
      );
    }
    if (widget.from != Offset.zero) {
      child = SlideTransition(
        position: Tween(begin: widget.from, end: Offset.zero).animate(_move),
        child: child,
      );
    }
    return FadeTransition(opacity: _fade, child: child);
  }
}

/// A number that counts up from 0 to [value] after [delay], e.g. the
/// result scores. Shows the final number straight away when animations
/// are turned off.
class CountUp extends StatefulWidget {
  final int value;
  final TextStyle style;
  final Duration delay;

  const CountUp({
    super.key,
    required this.value,
    required this.style,
    this.delay = Duration.zero,
  });

  @override
  State<CountUp> createState() => _CountUpState();
}

class _CountUpState extends State<CountUp> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.countUp,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Only this Text rebuilds as the number changes, not the screen.
    return AnimatedBuilder(
      animation: _t,
      builder: (context, _) =>
          Text('${(widget.value * _t.value).round()}', style: widget.style),
    );
  }
}
