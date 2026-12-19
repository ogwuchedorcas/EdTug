import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';

/// Retries a failed sign-in whenever the app returns to the foreground.
class AuthRetry extends ConsumerStatefulWidget {
  final Widget child;
  const AuthRetry({super.key, required this.child});

  @override
  ConsumerState<AuthRetry> createState() => _AuthRetryState();
}

class _AuthRetryState extends ConsumerState<AuthRetry> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _retryIfFailed);
  }

  void _retryIfFailed() {
    if (ref.read(uidProvider).hasError) {
      debugPrint('Auth: retrying sign-in after resume');
      ref.invalidate(uidProvider);
    }
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
