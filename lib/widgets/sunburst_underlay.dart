import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// A sunburst centred at (screen centre, [centerY]) and large enough to cover
/// the whole screen. Pass it to ScreenFrame's `underlay`.
class SunburstUnderlay extends StatelessWidget {
  final String asset;
  final double centerY;

  const SunburstUnderlay({
    super.key,
    required this.asset,
    required this.centerY,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // Distance to the farthest corner: a square this far out covers the screen.
    final dy = max(centerY, size.height - centerY);
    final reach = sqrt(pow(size.width / 2, 2) + dy * dy);

    return Positioned(
      left: size.width / 2 - reach,
      top: centerY - reach,
      width: reach * 2,
      height: reach * 2,
      child: RepaintBoundary(child: SvgPicture.asset(asset, fit: BoxFit.cover)),
    );
  }
}
