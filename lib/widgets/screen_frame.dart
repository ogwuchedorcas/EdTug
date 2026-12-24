import 'package:edtug/theme/app_background.dart';
import 'package:edtug/widgets/round_back_button.dart';
import 'package:flutter/material.dart';

import '../theme/app_layout.dart';

/// The frame every menu screen sits in: background, safe area, a centred
/// column that is wider on tablets, and side padding.
class ScreenFrame extends StatelessWidget {
  static const double _backTop = 20;
  static const double _backLeft = 24;
  static const double _backSize = RoundBackButton.size;

  final Widget child;
  final Widget? underlay;
  final double horizontalPadding;
  final bool showBackButton;
  final AppBackdrop backdrop;

  const ScreenFrame({
    super.key,
    required this.child,
    this.underlay,
    this.backdrop = AppBackdrop.plain,
    this.horizontalPadding = 24,
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final maxWidth = AppLayout.isLargeScreen(context)
        ? AppLayout.tabletMaxWidth
        : AppLayout.phoneMaxWidth;

    return AppBackground(
      backdrop: backdrop,
      underlay: underlay,
      child: SafeArea(
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Padding(
                  // Leave room at the top for the back button.
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    showBackButton ? _backTop + _backSize : 0,
                    horizontalPadding,
                    0,
                  ),
                  child: child,
                ),
              ),
            ),
            if (showBackButton)
              const Positioned(
                top: _backTop,
                left: _backLeft,
                child: RoundBackButton(),
              ),
          ],
        ),
      ),
    );
  }
}
