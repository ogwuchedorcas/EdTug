import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import 'danger_button.dart';
import 'primary_button.dart';
import 'secondary_button.dart';

/// The v3 confirm dialog (frame 26 "End tug?"): Tugsy on top, a title, a
/// message, a yellow "stay" button and a red "do it" button.
/// Returns true only if the player taps the red button.
Future<bool> showAppConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Keep playing',
}) async {
  final result = await _showCard<bool>(
    context,
    title: title,
    message: message,
    buttons: (ctx) => [
      PrimaryButton(
        label: cancelLabel,
        maxWidth: double.infinity,
        onPressed: () => Navigator.pop(ctx, false),
      ),
      DangerButton(
        label: confirmLabel,
        maxWidth: double.infinity,
        onPressed: () => Navigator.pop(ctx, true),
      ),
    ],
  );
  return result ?? false; // tapping outside counts as "stay"
}

/// The same card for something that is easy to undo (frame 43e "Sign out?"):
/// a yellow "do it" button and a white Cancel. True only if they choose it.
Future<bool> showAppChoice(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final result = await _showCard<bool>(
    context,
    title: title,
    message: message,
    buttons: (ctx) => [
      PrimaryButton(
        label: confirmLabel,
        maxWidth: double.infinity,
        onPressed: () => Navigator.pop(ctx, true),
      ),
      SecondaryButton(
        label: 'Cancel',
        maxWidth: double.infinity,
        onPressed: () => Navigator.pop(ctx, false),
      ),
    ],
  );
  return result ?? false;
}

/// The same card with one button, for things that are only good to know.
Future<void> showAppNotice(
  BuildContext context, {
  required String title,
  required String message,
}) => _showCard<void>(
  context,
  title: title,
  message: message,
  buttons: (ctx) => [
    PrimaryButton(
      label: 'Okay',
      maxWidth: double.infinity,
      onPressed: () => Navigator.pop(ctx),
    ),
  ],
);

Future<T?> _showCard<T>(
  BuildContext context, {
  required String title,
  required String message,
  required List<Widget> Function(BuildContext) buttons,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: AppColors.surfaceInverse.withAlpha(150),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.borderStrong, width: 3),
            boxShadow: AppShadows.chunky,
          ),
          // Scrolls if a short landscape screen can't fit it all.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.playerTwoSoft,
                    shape: BoxShape.circle,
                  ),
                  child: SvgPicture.asset(
                    'assets/images/tugsy.svg',
                    width: 72,
                    height: 64.8,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppText.heading,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppText.bodyMuted,
                ),
                const SizedBox(height: 4),
                for (final button in buttons(ctx)) ...[
                  const SizedBox(height: 12),
                  button,
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
