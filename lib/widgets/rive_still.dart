import 'package:rive/rive.dart' as rive;

/// "Reduce motion" for a Rive character: plays [seconds] in one go, unseen,
/// so any intro is over and the pose is the right one, then holds it still.
void holdStill(rive.RiveWidgetController controller, {double seconds = 4}) {
  // Small steps, as when it plays: Rive then passes through every state.
  const step = 1 / 30;
  for (var t = 0.0; t < seconds; t += step) {
    controller.stateMachine.advanceAndApply(step);
  }
  controller.active = false;
}
