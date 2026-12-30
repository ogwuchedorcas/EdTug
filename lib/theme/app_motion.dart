import 'package:flutter/material.dart';

/// One place for the app's animation timings, so every screen moves the
/// same way. Short and snappy: kids tap fast.
class AppMotion {
  AppMotion._();

  static const fast = Duration(milliseconds: 200); // small pops, switches
  static const page = Duration(milliseconds: 300); // page changes
  static const slide = Duration(milliseconds: 400); // tab changes
  static const medium = Duration(milliseconds: 350); // things arriving
  static const countUp = Duration(milliseconds: 700); // result scores

  static const enter = Curves.easeOutCubic; // arriving: quick, then gentle
  static const slideCurve = Curves.fastEaseInToSlowEaseOut; // the iPhone's
  static const pop = Curves.easeOutBack; // a small overshoot, for "pop"

  /// True when animations are turned off, in the phone's settings or with
  /// the app's own "Reduce motion" switch. Menus then just appear.
  /// The match and game over ignore the app's switch: they always animate.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [duration], or no time at all when animations are off.
  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;

  /// Zoom/fade for every page change, on Android and iPhone alike.
  static PageTransitionsTheme get pageTransitions => PageTransitionsTheme(
    builders: {
      for (final platform in TargetPlatform.values)
        platform: const _ZoomUnlessReduced(),
    },
  );
}

/// Flutter's zoom/fade page transition, skipped when animations are off.
///
/// The zoom transition takes a picture ("snapshot") of each page and
/// animates the picture, so the page isn't redrawn on every frame.
class _ZoomUnlessReduced extends PageTransitionsBuilder {
  const _ZoomUnlessReduced();

  static const _zoom = ZoomPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (AppMotion.reduced(context)) return child;
    return _zoom.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
