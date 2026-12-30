import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';

import '../data/account_server_client.dart';
import '../providers/account_provider.dart';
import '../theme/app_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/chunky_card.dart';
import '../widgets/danger_button.dart';
import '../widgets/header_page.dart';
import '../widgets/inline_alert.dart';
import '../widgets/screen_frame.dart';
import '../widgets/secondary_button.dart';

/// Frames 43c "Delete your account?" and 43d, while it is being deleted.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  bool _deleting = false;
  String? _problem;

  Future<void> _delete() async {
    setState(() {
      _deleting = true;
      _problem = null;
    });
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(accountActionsProvider).deleteAccount();
      navigator.popUntil((route) => route.isFirst); // Welcome is under here
      messenger.showSnackBar(
        const SnackBar(content: Text('Your account has been deleted')),
      );
    } catch (e) {
      debugPrint('Delete account failed: $e');
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _problem = e is AccountDeleteFailure
            ? e.message
            : 'Something went wrong. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // The phone's back button waits too, so the answer isn't missed.
    return PopScope(
      canPop: !_deleting,
      child: _deleting ? const _Deleting() : _question(),
    );
  }

  Widget _question() {
    return HeaderPage(
      title: 'Delete your account?',
      headerColor: AppColors.berry,
      footer: [
        const SizedBox(height: 8),
        DangerButton(
          label: 'Delete my account',
          maxWidth: double.infinity,
          onPressed: _delete,
        ),
        const SizedBox(height: 16),
        SecondaryButton(
          label: 'Keep my account',
          maxWidth: double.infinity,
          onPressed: () => Navigator.pop(context),
        ),
      ],
      children: [
        if (_problem != null) ...[
          InlineAlert(
            kind: AlertKind.error,
            title: 'Your account was not deleted',
            message: _problem!,
          ),
          const SizedBox(height: 16),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: SvgPicture.asset(
            'assets/images/tugsy.svg',
            width: 110,
            height: 110,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'We\'ll miss you! This will delete:',
          style: AppText.subheading,
        ),
        const SizedBox(height: 14),
        ChunkyCard(
          child: Column(
            children: [
              for (final (i, text) in const [
                'Your profile, name and avatar',
                'Quizzes made from your notes',
                'Your streak, stats and progress',
              ].indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(text, style: AppText.bodyStrong)),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        const InlineAlert(
          kind: AlertKind.warning,
          title: 'This can\'t be undone',
          message: 'If you play again later, you will start from zero.',
        ),
      ],
    );
  }
}

class _Deleting extends StatelessWidget {
  const _Deleting();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.decor,
        showBackButton: false,
        child: Center(
          child: ChunkyCard(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: 48,
                  child: CircularProgressIndicator(
                    strokeWidth: 6,
                    color: AppColors.error,
                    backgroundColor: AppColors.canvasAlt,
                  ),
                ),
                SizedBox(height: 20),
                Text(
                  'Deleting your account…',
                  textAlign: TextAlign.center,
                  style: AppText.heading,
                ),
                SizedBox(height: 8),
                Text(
                  'This takes a few seconds. Please keep the app open.',
                  textAlign: TextAlign.center,
                  style: AppText.bodyMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
