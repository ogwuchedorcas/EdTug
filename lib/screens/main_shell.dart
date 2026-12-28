import 'package:edtug/screens/home_screen.dart';
import 'package:edtug/screens/subjects_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_motion.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/app_nav_bar.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:flutter/material.dart';

/// The three tabs (Home / Study / Profile) with the bottom nav bar.
///
/// The tabs live in an IndexedStack, so switching tabs keeps each one's
/// scroll position. Screens opened FROM a tab (topics, setup, match...) are
/// pushed full-screen on top, without the bar, as in the Figma frames.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;

  // Tab change: the new tab fades in while growing slightly (0.96 -> 1).
  // The tabs stay in the IndexedStack, so nothing is rebuilt or lost.
  late final AnimationController _tab = AnimationController(
    vsync: this,
    duration: AppMotion.fast,
    value: 1,
  );
  late final Animation<double> _tabIn = CurvedAnimation(
    parent: _tab,
    curve: AppMotion.enter,
  );

  void _go(int i) {
    if (i == _index) return;
    setState(() => _index = i);
    if (!AppMotion.reduced(context)) _tab.forward(from: 0);
  }

  @override
  void dispose() {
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
        body: FadeTransition(
          opacity: _tabIn,
          child: ScaleTransition(
            scale: Tween(begin: 0.96, end: 1.0).animate(_tabIn),
            child: IndexedStack(
              index: _index,
              children: [
                HomeScreen(onPlay: () => _go(1)),
                const SubjectsScreen(mode: null), // mode is chosen after a topic
                const _ProfileComingSoon(),
              ],
            ),
          ),
        ),
        bottomNavigationBar: AppNavBar(index: _index, onTap: _go),
      ),
    );
  }
}

/// Placeholder until the Profile screen is designed (it's on the to-do list).
class _ProfileComingSoon extends StatelessWidget {
  const _ProfileComingSoon();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.decor,
        showBackButton: false,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Profile', style: AppText.title),
              SizedBox(height: 8),
              Text('Coming soon.', style: AppText.bodyMuted),
            ],
          ),
        ),
      ),
    );
  }
}
