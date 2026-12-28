import 'package:flutter/material.dart';

/// One place for the app's animation timings, so every screen moves the
/// same way. Short and snappy: kids tap fast.
class AppMotion {
  AppMotion._();

  static const fast = Duration(milliseconds: 200); // tabs, small pops
  static const page = Duration(milliseconds: 300); // page changes
  static const medium = Duration(milliseconds: 350); // things arriving
  static const countUp = Duration(milliseconds: 700); // result scores

  static const enter = Curves.easeOutCubic; // arriving: quick, then gentle
  static const pop = Curves.easeOutBack; // a small overshoot, for "pop"

  /// True when the phone's "remove animations" accessibility setting is
  /// on. Every animation in the app checks this and just appears instead.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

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
