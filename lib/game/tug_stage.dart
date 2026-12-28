import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;

import 'tug_game.dart';

/// What a boy is doing. The names match the "TugPhase" enum in
/// Tuggers.riv exactly, because they're sent to Rive as text.
enum TugPhase { pulling, won, lost }

/// Tuggers.riv, read once and shared, like Tugsy's file.
final tuggersFileProvider = FutureProvider<rive.File?>((ref) async {
  final file = await rive.File.asset(
    'assets/rive/Tuggers.riv',
    riveFactory: rive.Factory.rive,
  );
  ref.onDispose(() => file?.dispose());
  return file;
});

/// The tug scene: the Flame rope with the two Rive boys holding it.
///
/// Flame draws the rope and decides where the hands are; the boys are
/// ordinary Flutter widgets on top, moved each frame so their grip point
/// sits on the rope's hand point. Rive only animates their bodies.
///
/// Red (player one / you) is on the left, blue on the right.
class TugStage extends ConsumerWidget {
  final TugGame game;
  final TugPhase left;
  final TugPhase right;

  const TugStage({
    super.key,
    required this.game,
    this.left = TugPhase.pulling,
    this.right = TugPhase.pulling,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.watch(tuggersFileProvider).value;
    // Hide the placeholder hand dots once the boys can be drawn.
    game.showHandDots = file == null;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none, // a boy may lean a little past the edge
      children: [
        GameWidget(game: game),
        if (file != null) ...[
          _Tugger(file: file, game: game, side: _Side.red, phase: left),
          _Tugger(file: file, game: game, side: _Side.blue, phase: right),
        ],
      ],
    );
  }
}

/// Each boy's artboard and the hand that holds the rope (the one nearer
/// the middle), in artboard pixels. Read from the file's
/// Hand_Far_Control while pulling.
enum _Side {
  red('Tugger_Red', Offset(758, 777)),
  blue('Tugger_Blue', Offset(362, 777));

  final String artboard;
  final Offset grip;
  const _Side(this.artboard, this.grip);
}

class _Tugger extends StatefulWidget {
  final rive.File file;
  final TugGame game;
  final _Side side;
  final TugPhase phase;

  const _Tugger({
    required this.file,
    required this.game,
    required this.side,
    required this.phase,
  });

  @override
  State<_Tugger> createState() => _TuggerState();
}

class _TuggerState extends State<_Tugger> {
  static const _artboardSize = Size(1120, 1360);

  /// How tall a boy is, as a share of the tug scene's height.
  static const _heightShare = 0.9;

  rive.RiveWidgetController? _controller;
  rive.ViewModelInstance? _viewModel;

  @override
  void initState() {
    super.initState();
    try {
      _controller = rive.RiveWidgetController(
        widget.file,
        artboardSelector: rive.ArtboardSelector.byName(widget.side.artboard),
        stateMachineSelector: rive.StateMachineSelector.byName('Tug'),
      );
      // The "Tugger" view model holds the boy's phase.
      _viewModel = _controller!.dataBind(rive.DataBind.auto());
      _setPhase();
    } catch (e) {
      debugPrint('Tugger ${widget.side.artboard} failed: $e');
    }
  }

  void _setPhase() {
    _viewModel?.enumerator('phase')?.value = widget.phase.name;
  }

  @override
  void didUpdateWidget(_Tugger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase != widget.phase) _setPhase();
  }

  @override
  void dispose() {
    _viewModel?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();

    // Built once; only its position changes as the rope moves.
    final boy = RepaintBoundary(
      child: rive.RiveWidget(controller: controller, fit: rive.Fit.contain),
    );

    return ValueListenableBuilder<TugHands>(
      valueListenable: widget.game.hands,
      child: boy,
      builder: (context, hands, child) {
        if (hands.size.isEmpty) return const SizedBox.shrink();
        final scale = hands.size.height * _heightShare / _artboardSize.height;
        final hand = widget.side == _Side.red ? hands.left : hands.right;
        return Positioned(
          left: hand.dx - widget.side.grip.dx * scale,
          top: hand.dy - widget.side.grip.dy * scale,
          width: _artboardSize.width * scale,
          height: _artboardSize.height * scale,
          child: child!,
        );
      },
    );
  }
}
