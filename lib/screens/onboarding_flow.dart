import 'package:edtug/providers/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/auth_service.dart';
import '../widgets/google_sign_in_flow.dart';
import 'player_setup_screen.dart';
import 'sign_in_screen.dart';
import 'welcome_screen.dart';

enum _Step { welcome, signIn, setup }

class OnboardingFlow extends ConsumerStatefulWidget {
  const OnboardingFlow({super.key});

  @override
  ConsumerState<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends ConsumerState<OnboardingFlow> {
  _Step _step = _Step.welcome;
  bool _busy = false; // blocks double taps while Google is open

  void _go(_Step s) => setState(() => _step = s);

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _google() async {
    setState(() => _busy = true);
    try {
      final result = await continueWithGoogleFlow(context, ref);
      if (!mounted) return;
      switch (result) {
        case GoogleAuthResult.cancelled:
          break;
        case GoogleAuthResult.linked:
          _go(_Step.setup); // a brand-new player: carry on to setup
        case GoogleAuthResult.signedInToExisting:
          // The flow has already restored the profile, if there is one.
          if (ref.read(profileProvider).value != null) {
            _snack('Welcome back!');
          } else {
            _go(_Step.setup); // none on that account: let them set one up
          }
      }
    } on ProfileRestoreException catch (e) {
      debugPrint('Profile restore failed: $e');
      if (mounted) {
        _snack('Signed in, but we could not load your profile. Try again.');
      }
    } catch (e) {
      debugPrint('Google sign-in failed: $e');
      if (mounted) _snack('Could not sign in. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == _Step.welcome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_Step.welcome);
      },
      child: switch (_step) {
        _Step.welcome => WelcomeScreen(
          onStart: () => _go(_Step.setup),
          onCreateAccount: () => _go(_Step.signIn),
        ),
        _Step.signIn => SignInScreen(
          onGoogle: _busy ? null : _google,
          onSkip: () => _go(_Step.setup),
        ),
        _Step.setup => const PlayerSetupScreen(),
      },
    );
  }
}
