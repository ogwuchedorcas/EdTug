import 'package:edtug/screens/online_create_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/widgets/option_card.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/sky_header.dart';
import 'package:flutter/material.dart';

import 'online_join_screen.dart';

/// Frame 30: create a room or join one.
class OnlineHubScreen extends StatefulWidget {
  const OnlineHubScreen({super.key});

  @override
  State<OnlineHubScreen> createState() => _OnlineHubScreenState();
}

class _OnlineHubScreenState extends State<OnlineHubScreen> {
  bool _create = true; // frame 30 starts with "Create a room" chosen

  void _continue() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _create ? const OnlineCreateScreen() : const OnlineJoinScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxWidth = AppLayout.menuMaxWidth(context);
    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SkyHeader(
                      color: AppColors.grass,
                      title: 'Online tug',
                      subtitle:
                          'Play a friend on their own phone. One of you makes '
                          'a room, the other joins with the code.',
                    ),
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxWidth),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                          child: Column(
                            children: [
                              OptionCard(
                                emoji: '🏠',
                                title: 'Create a room',
                                subtitle:
                                    'Pick the topic and length, get a code to '
                                    'share',
                                selected: _create,
                                onTap: () => setState(() => _create = true),
                              ),
                              const SizedBox(height: 12),
                              OptionCard(
                                emoji: '🔑',
                                title: 'Join with a code',
                                subtitle:
                                    'Type the 6-character code your friend '
                                    'shares',
                                selected: !_create,
                                onTap: () => setState(() => _create = false),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: PrimaryButton(
                      label: 'Continue',
                      maxWidth: double.infinity,
                      onPressed: _continue,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
