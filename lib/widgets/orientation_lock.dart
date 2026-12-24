import 'package:edtug/theme/app_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppOrientation {
  AppOrientation._();

  /// On large screens Android 16 ignores orientation locks anyway, so we
  /// don't try. Menus and the match have to cope with either orientation.
  static bool get _onLargeScreen {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    return AppLayout.isLargeSize(view.physicalSize / view.devicePixelRatio);
  }

  static Future<void> portrait() => SystemChrome.setPreferredOrientations(
    _onLargeScreen ? DeviceOrientation.values : [DeviceOrientation.portraitUp],
  );

  /// Lets the phone turn freely (vs Tugsy follows the device orientation).
  static Future<void> any() =>
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);

  static Future<void> landscape() => SystemChrome.setPreferredOrientations(
    _onLargeScreen
        ? DeviceOrientation.values
        : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
  );
}

/// Forces landscape while its child is on screen, then returns to portrait.
class LandscapeOnly extends StatefulWidget {
  final Widget child;
  const LandscapeOnly({super.key, required this.child});

  @override
  State<LandscapeOnly> createState() => _LandscapeOnlyState();
}

class _LandscapeOnlyState extends State<LandscapeOnly> {
  @override
  void initState() {
    super.initState();
    AppOrientation.landscape();
  }

  @override
  void dispose() {
    AppOrientation.portrait();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Lets the phone rotate freely while its child is on screen, then returns
/// to portrait. Used by vs Tugsy, whose layout follows the device.
class AnyOrientation extends StatefulWidget {
  final Widget child;
  const AnyOrientation({super.key, required this.child});

  @override
  State<AnyOrientation> createState() => _AnyOrientationState();
}

class _AnyOrientationState extends State<AnyOrientation> {
  @override
  void initState() {
    super.initState();
    AppOrientation.any();
  }

  @override
  void dispose() {
    AppOrientation.portrait();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
