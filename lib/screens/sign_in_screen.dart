import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:flutter/material.dart';

class SignInScreen extends StatelessWidget {
  final VoidCallback? onGoogle;
    final bool showBackButton;
  const SignInScreen({super.key, required this.onGoogle, this.showBackButton = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenFrame(
        // Uses the Home decor for now.
        backdrop: AppBackdrop.signin,
        showBackButton: showBackButton,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 150),
                    // Placeholder until the books illustration is exported.
                    const SizedBox(
                      width: 92,
                      height: 81,
                      child: FittedBox(child: Text('📚')),
                    ),
                    const SizedBox(height: 13),
                    Text(
                      'Sign in to EDTug',
                      style: AppText.heading.copyWith(fontSize: 32),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Choose how you’d like to continue',
                      style: AppText.body.copyWith(color: AppColors.mutedText),
                    ),
                    const SizedBox(height: 60),
                    _ProviderButton(
                      label: 'Continue with Google',
                      icon: Image.asset(
                        'assets/images/google_g.png',
                        fit: BoxFit.contain,
                        // Shows a plain "G" until the real logo is added.
                        errorBuilder: (_, _, _) => const Center(
                          child: Text(
                            'G',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      onTap: onGoogle,
                    ),
                  ],
                ),
              ),
            ),
            Text(
              'A parent or guardian can complete account sign-in',
              textAlign: TextAlign.center,
              style: AppText.label.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _ProviderButton extends StatelessWidget {
  final String label;
  final Widget icon;
  final VoidCallback? onTap;

  const _ProviderButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 333),
      child: Material(
        color: AppColors.slate,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  SizedBox(width: 35, height: 34, child: icon),
                  const SizedBox(width: 29),
                  Expanded(
                    child: Text(
                      label,
                      style: AppText.label.copyWith(
                        color: Colors.white,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
