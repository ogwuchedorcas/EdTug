import 'package:edtug/screens/home_screen.dart';
import 'package:edtug/screens/profile_screen.dart';
import 'package:edtug/screens/subjects_screen.dart';
import 'package:edtug/theme/app_motion.dart';
import 'package:edtug/widgets/app_nav_bar.dart';
import 'package:flutter/material.dart';

/// The three tabs (Home / Study / Profile) with the bottom nav bar.
///
/// All three tabs stay alive, so switching keeps each one's scroll position.
/// Screens opened FROM a tab (topics, setup, match...) are pushed full-screen
/// on top, without the bar, as in the Figma frames.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;

  int _from = 0; // the tab we are leaving

  // Tab change, like a page on an iPhone: the tab further right slides over
  // the other, which moves only a third as far. It goes left or right to
  // match the bar below.
  late final AnimationController _tab = AnimationController(
    vsync: this,
    duration: AppMotion.slide,
    value: 1,
  );
  late final _slide = CurvedAnimation(
    parent: _tab,
    curve: AppMotion.slideCurve,
  );

  void _go(int i) {
    if (i == _index) return;
    setState(() {
      _from = _index;
      _index = i;
    });
    if (AppMotion.reduced(context)) {
      _tab.value = 1;
    } else {
      _tab.forward(from: 0);
    }
  }

  /// Tab [i], at its place in the slide. Hidden when it isn't part of it.
  Widget _tabPage(int i, Widget page) => AnimatedBuilder(
    animation: _slide,
    // Drawn once and then only moved.
    child: RepaintBoundary(child: page),
    builder: (context, child) {
      final current = i == _index;
      final leaving = i == _from && _tab.isAnimating;
      final other = current ? _from : _index;
      // Fully to the right for the upper tab, a third to the left for the one
      // under it.
      final away = i > other ? 1.0 : -1 / 3;
      final t = _slide.value;
      return Offstage(
        offstage: !current && !leaving,
        child: FractionalTranslation(
          translation: Offset(away * (current ? 1 - t : t), 0),
          child: child,
        ),
      );
    },
  );

  @override
  void dispose() {
    _slide.dispose();
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back on Study or Profile returns to Home; back on Home leaves the app.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(0);
      },
      child: Scaffold(
        // Later tabs are drawn on top of earlier ones, as the slide needs.
        body: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _tabPage(0, HomeScreen(onPlay: () => _go(1))),
              // mode is chosen after a topic
              _tabPage(1, const SubjectsScreen(mode: null)),
              _tabPage(2, ProfileScreen(onPlay: () => _go(1))),
            ],
          ),
        ),
        bottomNavigationBar: AppNavBar(index: _index, onTap: _go),
      ),
    );
  }
}
