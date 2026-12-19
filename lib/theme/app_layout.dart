import 'package:edtug/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Screen-size rules in one place, so "what counts as a tablet" is defined once.
class AppLayout {
  AppLayout._();

  static const double phoneMaxWidth = 440;
  static const double tabletMaxWidth = 560;
  static const double largeScreenBreakpoint = 600; // dp, shortest side
  static const double minMatchAspectRatio = 1.3; // width / height

  /// Takes a Size, not a context, so code without a context can use it too.
  static bool isLargeSize(Size size) =>
      size.shortestSide >= largeScreenBreakpoint;

  static bool isLargeScreen(BuildContext context) =>
      isLargeSize(MediaQuery.sizeOf(context));

  /// A tablet or unfolded foldable that isn't wide enough for the
  /// side-by-side match layout (for example, a tablet held in portrait).
  static bool tooNarrowForMatch(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return isLargeScreen(context) &&
        size.width / size.height < minMatchAspectRatio;
  }

  static double menuMaxWidth(BuildContext context) =>
      isLargeScreen(context) ? tabletMaxWidth : phoneMaxWidth;
}

/// Corner sizes from v3 (radius/sm, md, lg, full).
class AppRadius {
  AppRadius._();

  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double full = 999; // pill shape: rounder than any widget is tall
}

/// The v3 "Chunky" elevation: a solid dark copy 4 px below, no blur.
class AppShadows {
  AppShadows._();

  static const chunky = [
    BoxShadow(
      color: AppColors.borderStrong,
      offset: Offset(0, 4),
      blurRadius: 0,
    ),
  ];
}
