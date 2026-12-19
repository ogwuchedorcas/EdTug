import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_colors.dart';

/// Which background a screen wants. `plain` is flat beige.
enum AppBackdrop {
  plain(null),
  decor('assets/images/decor_home.svg'),
  welcome('assets/images/decor_welcome.svg'),
  detail('assets/images/decor_detail.svg'),
  result('assets/images/decor_result.svg'),
  signin('assets/images/decor_signin.svg');

  const AppBackdrop(this.asset);
  final String? asset;
}

class AppBackground extends StatelessWidget {
  final Widget child;
  final AppBackdrop backdrop;
  final Widget? underlay; // drawn between the beige and the decor

  const AppBackground({
    super.key,
    required this.child,
    this.backdrop = AppBackdrop.plain,
    this.underlay,
  });

  @override
  Widget build(BuildContext context) {
    final asset = backdrop.asset;
    final full = MediaQuery.sizeOf(
      context,
    ); // full window, ignores the keyboard
    return ColoredBox(
      color: AppColors.beige,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (underlay != null) underlay!,
          if (asset != null)
            // Isolates the ~100 static shapes so they aren't redrawn
            // every time something in front of them changes.
            RepaintBoundary(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minWidth: full.width,
                maxWidth: full.width,
                minHeight: full.height,
                maxHeight: full.height,
                child: SvgPicture.asset(
                  asset,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}
