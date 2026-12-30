import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/account_server_client.dart';
import '../data/server_address.dart';
import 'auth_providers.dart';
import 'profile_providers.dart';
import 'progress_provider.dart';
import 'quiz_providers.dart';

final accountServerProvider = Provider<AccountServerClient>(
  (ref) => AccountServerClient(
    address: serverAddress('/api/delete-account'),
    auth: ref.watch(authServiceProvider),
  ),
);

final accountActionsProvider = Provider<AccountActions>(AccountActions.new);

/// Leaving an account, one way or the other. Afterwards the phone is like
/// new: a fresh guest, and the Welcome screen.
class AccountActions {
  AccountActions(this._ref);
  final Ref _ref;

  /// Sends anything unsaved to the account first, so nothing is lost. If that
  /// fails (no internet, say), it throws and the player stays signed in.
  Future<void> signOut() async {
    final uid = _ref.read(authServiceProvider).currentUid;
    if (uid != null) {
      await Future.wait([
        _ref.read(profileProvider.notifier).syncWith(uid),
        _ref.read(progressProvider.notifier).syncWith(uid),
      ]).timeout(const Duration(seconds: 12));
    }
    await _leave();
  }

  /// Throws an [AccountDeleteFailure] if the server couldn't do it; then
  /// nothing on the phone has changed.
  Future<void> deleteAccount() async {
    await _ref.read(accountServerProvider).deleteAccount();
    await _leave();
  }

  Future<void> _leave() async {
    await _ref.read(authServiceProvider).signOut();
    await _ref.read(profileProvider.notifier).forget();
    // Together, with no wait between them: otherwise the old progress could
    // be uploaded to the new guest.
    _ref.read(progressProvider.notifier).forget();
    _ref.invalidate(uidProvider);
    _ref.invalidate(setsProvider);
  }
}
