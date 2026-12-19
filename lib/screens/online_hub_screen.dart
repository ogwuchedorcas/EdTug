import 'package:edtug/screens/online_create_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:flutter/material.dart';

import 'online_join_screen.dart';

/// Frame 30: create a room or join one.
class OnlineHubScreen extends StatefulWidget {
  const OnlineHubScreen({super.key});

  @override
  State<OnlineHubScreen> createState() => _OnlineHubScreenState();
}

class _OnlineHubScreenState extends State<OnlineHubScreen> {
  bool _create = false; // Create is built later, so Join starts selected

  void _continue() {
        if (_create) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const OnlineCreateScreen()),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OnlineJoinScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.decor,
        showBackButton: true,
        horizontalPadding: 24,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 40),
                    const Text('Online tug', style: AppText.title),
                    const SizedBox(height: 10),
                    const Text(
                      'Play a friend on their own phone. One of you makes a '
                      'room, the other joins with the code.',
                      style: AppText.body,
                    ),
                    const SizedBox(height: 32),
                    _OptionCard(
                      emoji: '🏠',
                      title: 'Create a room',
                      subtitle: 'Pick the topic and length, get a code to share',
                      selected: _create,
                      onTap: () => setState(() => _create = true),
                    ),
                    const SizedBox(height: 16),
                    _OptionCard(
                      emoji: '🔑',
                      title: 'Join with a code',
                      subtitle: 'Type the 6-character code your friend shares',
                      selected: !_create,
                      onTap: () => setState(() => _create = false),
                    ),
                  ],
                ),
              ),
            ),
            PrimaryButton(label: 'Continue', onPressed: _continue),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _OptionCard({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppColors.ink : Colors.transparent,
              width: 3,
            ),
          ),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 30)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.label),
                    const SizedBox(height: 4),
                    Text(subtitle, style: AppText.body.copyWith(fontSize: 14)),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle : Icons.circle_outlined,
                color: AppColors.ink,
              ),
            ],
          ),
        ),
      ),
    );
  }
}