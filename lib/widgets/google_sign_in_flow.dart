import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/auth_service.dart';
import '../providers/auth_providers.dart';
import '../providers/profile_providers.dart';
import '../providers/progress_provider.dart';
import '../providers/quiz_providers.dart';

/// Google sign-in worked, but the account's profile could not be downloaded.
class ProfileRestoreException implements Exception {
  const ProfileRestoreException(this.cause);
  final Object cause;

  @override
  String toString() => 'ProfileRestoreException: $cause';
}

/// "Continue with Google" for any screen. Returns what happened so the caller
/// decides what to show. Throws if sign-in fails, or a
/// [ProfileRestoreException] if only the profile download failed.
///
/// The screen is greyed out and ignores taps until it finishes.
Future<GoogleAuthResult> continueWithGoogleFlow(
  BuildContext context,
  WidgetRef ref,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final blocker = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false, // the phone's back button too
      child: Center(
        child: CircularProgressIndicator(
          color: Colors.white,
          semanticsLabel: 'Signing in',
        ),
      ),
    ),
  );
  navigator.push(blocker);
  try {
    return await _signIn(context, ref);
  } finally {
    // Remove exactly this layer, whatever else is open by now.
    if (blocker.isActive) navigator.removeRoute(blocker);
  }
}

/// The flow above for a button on a page that stays open (Profile, Account):
/// it only has to tell the player how it went.
Future<void> saveProgressWithGoogle(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  void say(String text) =>
      messenger.showSnackBar(SnackBar(content: Text(text)));
  try {
    switch (await continueWithGoogleFlow(context, ref)) {
      case GoogleAuthResult.cancelled:
        break;
      case GoogleAuthResult.linked:
        say('Progress saved');
      case GoogleAuthResult.signedInToExisting:
        say('Welcome back!');
    }
  } on ProfileRestoreException catch (e) {
    debugPrint('Profile restore failed: $e');
    say('Signed in. We will load your profile when you are back online.');
  } catch (e) {
    debugPrint('Google sign-in failed: $e');
    say('Could not sign in. Please try again.');
  }
}

Future<GoogleAuthResult> _signIn(BuildContext context, WidgetRef ref) async {
  // Grab this now: the screen may be gone by the time Google answers.
  final container = ProviderScope.containerOf(context, listen: false);

  final hasProfile = container.read(profileProvider).value != null;

  final result = await container
      .read(authServiceProvider)
      .continueWithGoogle(
        confirmSwitch: ({required expired}) =>
            _confirmSwitch(context, hasProfile, expired),
      );

  // The uid may have changed, so everything keyed by it must be retaken.
  container.invalidate(uidProvider);
  container.invalidate(setsProvider);

  if (result == GoogleAuthResult.signedInToExisting) {
    final uid = container.read(authServiceProvider).currentUid!;
    try {
      await container.read(profileProvider.notifier).syncWith(uid);
    } catch (e) {
      throw ProfileRestoreException(e);
    }
    try {
      await container.read(progressProvider.notifier).syncWith(uid);
    } catch (e) {
      // The profile is back, so sign-in worked. progressSyncProvider retries,
      // and until then the account's own progress can't be overwritten.
      debugPrint('Progress: restore failed, will retry: $e');
    }
  }
  return result;
}

/// The question the auth service asks before replacing this phone's account.
/// [hasProfile] is false during onboarding, when there is nothing to replace.
/// [expired] means the account saved on this phone no longer exists.
Future<bool> _confirmSwitch(
  BuildContext context,
  bool hasProfile,
  bool expired,
) async {
  if (expired && !hasProfile) return true; // nothing here to lose
  if (!context.mounted) return false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Switch accounts?'),
      content: Text(
        expired
            ? 'The sign-in saved on this phone has expired. If this Google '
                  'account already has an EDTug profile, it will replace the '
                  'profile and progress on this phone. If not, yours are kept.'
            : hasProfile
            ? 'This Google account already has an EDTug profile. If you '
                  'switch, the profile and progress on this phone will be '
                  'replaced by that one.'
            : 'This Google account has already been used with EDTug. Switch '
                  'to it on this phone?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(hasProfile ? 'Keep this one' : 'Not now'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Switch'),
        ),
      ],
    ),
  );
  return ok ?? false;
}
