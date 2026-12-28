import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_colors.dart';

/// Which background a screen wants. `plain` is flat canvas colour.
enum AppBackdrop {
  plain(null),
  decor('assets/images/bg_decor.svg'), // v3 BG/Decor
  welcome('assets/images/bg_welcome.svg'), // v3 01 Welcome background
  detail('assets/images/decor_detail.svg'),
  result('assets/images/decor_result.svg'),
  // Welcome background without its rays: the result screen turns them
  // separately (RotatingSunburst).
  celebrate('assets/images/bg_result.svg'),
  signin('assets/images/bg_decor.svg'); // v3 uses BG/Decor here too

  const AppBackdrop(this.asset);
  final String? asset;
}

class AppBackground extends StatelessWidget {
  final Widget child;
  final AppBackdrop backdrop;
  final Widget? underlay; // drawn between the canvas colour and the decor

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
    return AppBackdropScope(
      asset: asset,
      child: ColoredBox(
        color: AppColors.canvas,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (underlay != null) underlay!,
            if (asset != null) BackdropDecor(asset: asset),
            child,
          ],
        ),
      ),
    );
  }
}

/// Tells widgets inside an [AppBackground] which decor the page uses, so
/// coloured headers can draw the same symbols on top of their colour.
class AppBackdropScope extends InheritedWidget {
  final String? asset;
  const AppBackdropScope({super.key, required this.asset, required super.child});

  static String? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppBackdropScope>()?.asset;

  @override
  bool updateShouldNotify(AppBackdropScope oldWidget) =>
      asset != oldWidget.asset;
}

/// The decor picture, sized to the whole window and pinned to the top of
/// the screen, so a copy drawn inside a header or panel lines up with the
/// one behind the page.
class BackdropDecor extends StatefulWidget {
  final String asset;
  const BackdropDecor({super.key, required this.asset});

  @override
  State<BackdropDecor> createState() => _BackdropDecorState();
}

class _BackdropDecorState extends State<BackdropDecor> {
  double _top = 0; // how far below the top of the screen this box starts

  void _measure() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    if ((top - _top).abs() > 0.5) setState(() => _top = top);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final full = MediaQuery.sizeOf(context); // full window, ignores keyboard
    // Isolates the ~100 static shapes so they aren't redrawn every time
    // something in front of them changes.
    return IgnorePointer(
      child: RepaintBoundary(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minWidth: full.width,
          maxWidth: full.width,
          minHeight: full.height,
          maxHeight: full.height,
          child: Transform.translate(
            offset: Offset(0, -_top),
            child: SvgPicture.asset(
              widget.asset,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
          ),
        ),
      ),
    );
  }
}

/// A coloured header, hero or panel, with the page's decor symbols drawn
/// over the colour (as in v3). Rounded at the bottom unless radius is 0.
/// Only the colour and symbols are clipped, so content (like the vs badge)
/// can still overhang the edge.
class HeaderBand extends StatelessWidget {
  final Color color;
  final double radius;
  final Widget? child; // null = just the band (e.g. behind a Stack)

  const HeaderBand({
    super.key,
    required this.color,
    this.radius = 36,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final asset = AppBackdropScope.of(context);
    return SizedBox(
      width: double.infinity,
      child: Stack(
        // Passes the full width down, like the old Container did.
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(radius),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: color),
                  if (asset != null) BackdropDecor(asset: asset),
                ],
              ),
            ),
          ),
          child ?? const SizedBox.expand(),
        ],
      ),
    );
  }
}
