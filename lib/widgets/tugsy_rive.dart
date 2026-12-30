import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:rive/rive.dart' as rive;

import '../theme/app_motion.dart';
import 'rive_still.dart';

/// Tugsy's poses. Each one is a state machine on the "Tugsy" artboard in
/// assets/rive/Tugsy.riv; [machine] is its exact name in the Rive editor.
enum TugsyPose {
  bookStack('Book Stack'),
  home('Home'),
  gameWon1('Game Won 1'), // victory jump: winner under 80% accuracy
  gameWon2('Game Won 2'), // trophy: winner on 80% or more
  gameDraw('Game Draw'),
  gameLost('Game Lost'),
  reading('Reading'),
  glasses('Glasses'),
  sport('Sport'),
  scarf('Scarf');

  final String machine;
  const TugsyPose(this.machine);
}

/// The Tugsy file, read once and shared by every Tugsy on every screen.
/// It stays loaded for as long as the app runs. Null if it couldn't load.
final tugsyFileProvider = FutureProvider<rive.File?>((ref) async {
  final file = await rive.File.asset(
    'assets/rive/Tugsy.riv',
    riveFactory: rive.Factory.rive,
  );
  ref.onDispose(() => file?.dispose());
  return file;
});

/// An animated Tugsy in one [pose].
///
/// While the file loads the box stays empty; if the file or the pose can't
/// load, the old static tugsy.svg is shown, so the screen is never blank.
class TugsyRive extends ConsumerStatefulWidget {
  final TugsyPose pose;
  final double width;
  final double height;

  const TugsyRive({
    super.key,
    required this.pose,
    required this.width,
    required this.height,
  });

  /// Tags: wrap him in TugsyHero(tag: ...) on two screens and he
  /// flies from one to the other during the page change.
  static const heroOnboarding = 'tugsy-onboarding'; // Welcome -> Sign-in
  static const heroVs = 'tugsy-vs'; // vs Tugsy tile -> vs Tugsy setup

  @override
  ConsumerState<TugsyRive> createState() => TugsyRiveState();
}

/// Tugsy flying from one screen to the next, unless "Reduce motion" is on.
class TugsyHero extends StatelessWidget {
  final String tag;
  final Widget child;
  const TugsyHero({super.key, required this.tag, required this.child});

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !AppMotion.reduced(context),
    child: Hero(tag: tag, child: child),
  );
}

/// Public so a screen can hold a GlobalKey<TugsyRiveState> and call [fire].
class TugsyRiveState extends ConsumerState<TugsyRive> {
  // Plays one pose from the shared file. Each Tugsy on screen has its own
  // controller (so two Tugsys can show different poses); the file itself is
  // shared and is not freed here.
  rive.RiveWidgetController? _controller;
  bool _failed = false;
  bool _still = false; // "Reduce motion" is on

  // Tugsy's triggers (play, tapTugsy, tapBook, lookReset) live in a Rive
  // "view model" called TugsyHome, not in state machine inputs. Binding it
  // connects those triggers to the state machine; without it, nothing that
  // waits on them can happen.
  rive.ViewModelInstance? _viewModel;

  /// Fires one of Tugsy's triggers by name, e.g. fire('tapTugsy').
  /// Does nothing if the animation isn't loaded or has no such trigger.
  void fire(String trigger) => _viewModel?.trigger(trigger)?.trigger();

  void _makeController(rive.File file) {
    try {
      _controller = rive.RiveWidgetController(
        file,
        artboardSelector: rive.ArtboardSelector.byName('Tugsy'),
        stateMachineSelector: rive.StateMachineSelector.byName(
          widget.pose.machine,
        ),
      );
      try {
        // Binds the artboard's default view model (TugsyHome).
        _viewModel = _controller!.dataBind(rive.DataBind.auto());
      } catch (e) {
        debugPrint('TugsyRive: no view model to bind: $e');
      }
      if (_still) holdStill(_controller!);
    } catch (e) {
      // e.g. a state machine renamed in Rive but not in TugsyPose.
      debugPrint('TugsyRive: no pose "${widget.pose.machine}": $e');
      _failed = true;
    }
  }

  void _dropController() {
    _viewModel?.dispose();
    _viewModel = null;
    _controller?.dispose();
    _controller = null;
    _failed = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = AppMotion.reduced(context);
    if (still == _still) return;
    _still = still;
    final controller = _controller;
    if (controller == null) return;
    if (still) {
      holdStill(controller);
    } else {
      controller.active = true;
    }
  }

  @override
  void didUpdateWidget(TugsyRive oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A different pose needs a new controller on the same file.
    if (oldWidget.pose != widget.pose) _dropController();
  }

  @override
  void dispose() {
    // Rive's order: view model, then controller. The shared file stays.
    _viewModel?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final file = ref.watch(tugsyFileProvider);
    final Widget child = switch (file) {
      AsyncData(value: final f?) => _animated(f),
      AsyncData() => _fallback('the file did not load'),
      AsyncError(:final error) => _fallback(error),
      _ => const SizedBox.shrink(), // still loading
    };
    return SizedBox(width: widget.width, height: widget.height, child: child);
  }

  Widget _animated(rive.File file) {
    if (_controller == null && !_failed) _makeController(file);
    final controller = _controller;
    if (controller == null) return _fallback('pose not found');
    return rive.RiveWidget(controller: controller, fit: rive.Fit.contain);
  }

  Widget _fallback(Object reason) {
    debugPrint('TugsyRive (${widget.pose.machine}): $reason');
    return SvgPicture.asset('assets/images/tugsy.svg', fit: BoxFit.contain);
  }
}
