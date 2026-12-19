import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/auth_service.dart';
import '../providers/auth_providers.dart';
import '../providers/profile_providers.dart';
import '../providers/quiz_providers.dart';

/// "Continue with Google" for any screen. Returns what happened so the caller
/// decides what to show. Throws if sign-in fails.
Future<GoogleAuthResult> continueWithGoogleFlow(
  BuildContext context,
  WidgetRef ref,
) async {
  // Grab this now: the screen may be gone by the time Google answers.
  final container = ProviderScope.containerOf(context, listen: false);

  final result = await container
      .read(authServiceProvider)
      .continueWithGoogle(confirmSwitch: () => _confirmSwitch(context));

  // The uid may have changed, so everything keyed by it must be retaken.
  container.invalidate(uidProvider);
  container.invalidate(setsProvider);

  if (result == GoogleAuthResult.signedInToExisting) {
    await _restoreAfterSwitch(container);
  }
  return result;
}

/// The question the auth service asks before replacing this phone's account.
Future<bool> _confirmSwitch(BuildContext context) async {
  if (!context.mounted) return false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Switch accounts?'),
      content: const Text(
        'This Google account already has an EDTug profile. If you switch, '
        'the profile on this phone will be replaced by that one.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Keep this one'),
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

/// After switching accounts: fetch that account's profile. If it has none,
/// give it the profile that was on this phone.
Future<void> _restoreAfterSwitch(ProviderContainer container) async {
  final uid = container.read(authServiceProvider).currentUid;
  if (uid == null) return;
  final notifier = container.read(profileProvider.notifier);
  final mine = container.read(profileProvider).value;
  final restored = await notifier.restoreFromCloud(uid);
  if (!restored && mine != null) await notifier.save(mine);
}