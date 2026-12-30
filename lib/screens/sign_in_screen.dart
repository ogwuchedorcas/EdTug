import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/google_button.dart';
import 'package:edtug/widgets/inline_alert.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:edtug/widgets/secondary_button.dart';
import 'package:edtug/widgets/tugsy_rive.dart';
import 'package:flutter/material.dart';

/// Frame 02 Sign in. Google only: Facebook and email from the frame are left
/// out on purpose (Facebook and X sign-in were decided against).
class SignInScreen extends StatelessWidget {
  final VoidCallback? onGoogle; // null while Google is open (blocks taps)
  final VoidCallback? onSkip; // null = just go back
  final bool showBackButton;

  const SignInScreen({
    super.key,
    required this.onGoogle,
    this.onSkip,
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.signin,
        showBackButton: showBackButton,
        // Top part scrolls on short screens; the alert and Skip stay at the
        // bottom.
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 24),
                    // Animated Tugsy reading, at its Figma size (frame 02).
                    const TugsyHero(
                      tag: TugsyRive.heroOnboarding,
                      child: TugsyRive(
                        pose: TugsyPose.reading,
                        width: 182,
                        height: 194,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Save your progress',
                      textAlign: TextAlign.center,
                      style: AppText.title,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Sign in to keep your streak, stats and saved quizzes '
                      'on any device.',
                      textAlign: TextAlign.center,
                      style: AppText.bodyMuted,
                    ),
                    const SizedBox(height: 48),
                    GoogleButton(onTap: onGoogle),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            const InlineAlert(
              title: 'Under 13?',
              message:
                  'Ask a parent or guardian to finish signing in with you.',
            ),
            const SizedBox(height: 24),
            SecondaryButton(
              label: 'Skip for now',
              maxWidth: double.infinity,
              onPressed: onSkip ?? () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
