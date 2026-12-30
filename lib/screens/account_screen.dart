import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';

import '../providers/account_provider.dart';
import '../providers/auth_providers.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_dialog.dart';
import '../widgets/chunky_card.dart';
import '../widgets/google_button.dart';
import '../widgets/google_sign_in_flow.dart';
import '../widgets/header_page.dart';
import '../widgets/inline_alert.dart';
import '../widgets/settings_list.dart';
import 'delete_account_screen.dart';

/// Frames 43 and 43b. Signing in on this page turns it from one into the
/// other.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(isAnonymousProvider) ? const _Guest() : const _SignedIn();
}

class _SignedIn extends ConsumerStatefulWidget {
  const _SignedIn();

  @override
  ConsumerState<_SignedIn> createState() => _SignedInState();
}

class _SignedInState extends ConsumerState<_SignedIn> {
  bool _leaving = false;

  Future<void> _signOut() async {
    final sure = await showAppChoice(
      context,
      title: 'Sign out?',
      message:
          'Your progress is saved to your Google account. Sign in again any '
          'time to pick up where you left off.',
      confirmLabel: 'Sign out',
    );
    if (!sure || !mounted) return;
    setState(() => _leaving = true);
    final navigator = Navigator.of(context);
    try {
      await ref.read(accountActionsProvider).signOut();
      navigator.popUntil((route) => route.isFirst); // Welcome is under here
    } catch (e) {
      debugPrint('Sign-out failed: $e');
      if (!mounted) return;
      setState(() => _leaving = false);
      await showAppNotice(
        context,
        title: 'Not signed out',
        message:
            'We could not save your latest progress first. Check your '
            'internet connection, then try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(authServiceProvider).email;
    return PopScope(
      canPop: !_leaving,
      child: AbsorbPointer(
        absorbing: _leaving,
        child: HeaderPage(
          title: 'Account',
          subtitle: 'Manage how you sign in.',
          children: [
            ChunkyCard(
              child: Row(
                children: [
                  const GoogleMark(size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Signed in with Google',
                          style: AppText.caption,
                        ),
                        if (email != null) ...[
                          const SizedBox(height: 2),
                          Text(email, style: AppText.bodyStrong),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SettingsList(
              rows: [
                SettingsRow(
                  emoji: '🚪',
                  color: AppColors.sunSoft,
                  title: 'Sign out',
                  caption: 'You can sign back in any time',
                  trailing: _leaving
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        )
                      : null,
                  onTap: _signOut,
                ),
                SettingsRow(
                  emoji: '🗑️',
                  color: AppColors.errorSoft,
                  title: 'Delete account',
                  caption: 'Permanently delete your account',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const DeleteAccountScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Guest extends ConsumerWidget {
  const _Guest();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HeaderPage(
      title: 'Account',
      subtitle: 'Sign in to keep your progress safe.',
      children: [
        ChunkyCard(
          child: Column(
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
                  height: 72,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'You\'re playing as a guest',
                textAlign: TextAlign.center,
                style: AppText.heading,
              ),
              const SizedBox(height: 8),
              const Text(
                'If you change or lose this phone, your streak and goals are '
                'gone. Sign in so they follow you.',
                textAlign: TextAlign.center,
                style: AppText.bodyMuted,
              ),
              const SizedBox(height: 16),
              GoogleButton(onTap: () => saveProgressWithGoogle(context, ref)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const InlineAlert(
          title: 'Why Google?',
          message: 'It\'s the quickest safe sign-in. A grown-up can help you.',
        ),
      ],
    );
  }
}
