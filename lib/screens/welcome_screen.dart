import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:edtug/widgets/secondary_button.dart';
import 'package:edtug/widgets/tugsy_rive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

/// Frame 01 Welcome: Tugsy, the wordmark, a tagline and two buttons.
class WelcomeScreen extends StatelessWidget {
  final VoidCallback onStart; // "Let's play" -> player setup
  final VoidCallback onCreateAccount; // "Create an account" -> sign in

  const WelcomeScreen({
    super.key,
    required this.onStart,
    required this.onCreateAccount,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.welcome,
        showBackButton: false,
        horizontalPadding: 32,
        // Top part scrolls on short screens; the buttons stay at the bottom.
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 76),
                    // Animated Tugsy, "Book Stack" pose, at its Figma size.
                    // Flies to the Sign-in screen (same Hero tag there).
                    const TugsyHero(
                      tag: TugsyRive.heroOnboarding,
                      child: TugsyRive(
                        pose: TugsyPose.bookStack,
                        width: 276,
                        height: 295,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SvgPicture.asset(
                      'assets/images/wordmark.svg',
                      width: 156,
                      height: 71.5,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Answer questions to pull the rope your way.\n'
                      'Study meets tug-of-war.',
                      textAlign: TextAlign.center,
                      style: AppText.subheading.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
            PrimaryButton(
              label: 'Let\'s play',
              onPressed: onStart,
              maxWidth: double.infinity,
            ),
            const SizedBox(height: 20),
            SecondaryButton(
              label: 'Create an account',
              onPressed: onCreateAccount,
              maxWidth: double.infinity,
            ),
            const SizedBox(height: 20),
            const Text(
              'Play as a guest — sign in later to save progress.',
              textAlign: TextAlign.center,
              style: AppText.caption,
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
