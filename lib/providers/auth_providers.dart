import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/auth_service.dart';
import '../data/firebase_auth_service.dart';

final authServiceProvider = Provider<AuthService>(
  (ref) => FirebaseAuthService(),
);

/// Starts sign-in the first time it's read. Retry with ref.invalidate(uidProvider).
final uidProvider = FutureProvider<String>(
  (ref) => ref.read(authServiceProvider).ensureSignedIn(),
);

/// True while the player hasn't linked a real account. Recomputes whenever
/// the uid is re-resolved (after linking or switching accounts).
final isAnonymousProvider = Provider<bool>((ref) {
  ref.watch(uidProvider);
  return ref.read(authServiceProvider).isAnonymous;
});
