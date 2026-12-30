import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import '../core/app_info.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import '../widgets/app_dialog.dart';
import '../widgets/chunky_card.dart';
import '../widgets/header_page.dart';
import '../widgets/primary_button.dart';
import '../widgets/tugsy_rive.dart';

/// Frame 46 Help & about. The policy link and Contact us say "coming soon"
/// until there is a web page and an email address to open.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return HeaderPage(
      title: 'Help & about',
      subtitle: 'Get help, see how we use your info, and learn about EdTug.',
      footer: [
        const SizedBox(height: 8),
        PrimaryButton(
          label: '✉️  Contact us',
          maxWidth: double.infinity,
          onPressed: () => showAppNotice(
            context,
            title: 'Coming soon',
            message: 'Soon you\'ll be able to write to us from here.',
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Send us feedback or ideas. We reply within 2 days.',
          textAlign: TextAlign.center,
          style: AppText.caption,
        ),
      ],
      children: [
        const Center(
          child: TugsyRive(pose: TugsyPose.reading, width: 160, height: 172),
        ),
        const SizedBox(height: 4),
        SvgPicture.asset(
          'assets/images/wordmark.svg',
          height: 38,
          semanticsLabel: 'EDTug',
        ),
        const SizedBox(height: 4),
        const Text(
          'Version $appVersion',
          textAlign: TextAlign.center,
          style: AppText.caption,
        ),
        const SizedBox(height: 14),
        const Text('Privacy & legal', style: AppText.subheading),
        const SizedBox(height: 14),
        const _WhatWeStore(),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () => showAppNotice(
              context,
              title: 'Coming soon',
              message: 'We\'re still writing our privacy policy and terms.',
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'Read more in our privacy policy and terms',
                style: AppText.bodyStrong.copyWith(
                  color: AppColors.brandPrimary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Keep this true: it must match what the app and the server really save.
class _WhatWeStore extends StatelessWidget {
  const _WhatWeStore();

  static const _items = [
    ('🦊', 'Your nickname and avatar, so friends know it\'s you'),
    ('🎂', 'Your age group, and your email if you sign in with Google'),
    ('📈', 'Your streak and goals, so you can see your progress'),
    ('📄', 'Quizzes made from your notes. We don\'t keep the notes'),
  ];

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      color: AppColors.grassSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('What EdTug stores, and why', style: AppText.bodyStrong),
          for (final (emoji, text) in _items) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Text(emoji, style: const TextStyle(fontSize: 16)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(text, style: AppText.body)),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: AppColors.borderStrong, width: 2),
            ),
            child: const Text(
              '💚  We never sell your data.',
              style: AppText.label,
            ),
          ),
        ],
      ),
    );
  }
}
