import 'package:edtug/screens/online_hub_screen.dart';
import 'package:edtug/screens/subjects_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:flutter/material.dart';

import '../core/models/match_mode.dart';

class ModeScreen extends StatefulWidget {
  const ModeScreen({super.key});

  @override
  State<ModeScreen> createState() => _ModeScreenState();
}

class _ModeScreenState extends State<ModeScreen> {
  MatchMode? _selected;
  bool _online = false;

  void _continue() {
    if (_online) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const OnlineHubScreen()),
      );
      return;
    }
    final mode = _selected;
    if (mode == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SubjectsScreen(mode: mode)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.decor,
        horizontalPadding: 35,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 36),
                    const Text('Choose your tug', style: AppText.title),
                    const SizedBox(height: 13),
                    const Text(
                      'Most correct answers wins the pull.',
                      style: AppText.body,
                    ),
                    const SizedBox(height: 37),
                    _ModeCard(
                      emoji: '🦁',
                      iconColor: const Color(0xFFFFF4B8),
                      title: 'Local tug',
                      subtitle: 'Pass the device and take turns',
                      selected: _selected == MatchMode.local,
                      onTap: () => setState(() {
                        _selected = MatchMode.local;
                        _online = false;
                      }),
                    ),
                    const SizedBox(height: 34),
                    _ModeCard(
                      emoji: '🤖',
                      iconColor: const Color(0xFFD8F0E4),
                      title: 'Tug vs AI',
                      subtitle: 'Practice against Tugsy, solo',
                      selected: _selected == MatchMode.ai,
                      onTap: () => setState(() {
                        _selected = MatchMode.ai;
                        _online = false;
                      }),
                    ),
                    const SizedBox(height: 34),
                    _ModeCard(
                      emoji: '🧑‍🤝‍🧑',
                      iconColor: Color(0xFF7ED8FF),
                      title: 'Online tug',
                      subtitle: 'Real-time matches with friends',
                      selected: _online,
                      onTap: () => setState(() {
                        _selected = null;
                        _online = true;
                      }),
                    ),
                  ],
                ),
              ),
            ),
            PrimaryButton(
              label: 'Continue',

              onPressed: (_selected == null && !_online) ? null : _continue,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  final String emoji;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap; // null = not selectable

  const _ModeCard({
    required this.emoji,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.slate,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected ? AppColors.orange : Colors.transparent,
              width: 3,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 55,
                height: 55,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: iconColor,
                  shape: BoxShape.circle,
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 26)),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(title, style: AppText.onDark)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(subtitle, style: AppText.onDark),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// class _Badge extends StatelessWidget {
//   final String label;
//   const _Badge(this.label);

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       height: 20,
//       padding: const EdgeInsets.symmetric(horizontal: 11),
//       alignment: Alignment.center,
//       decoration: BoxDecoration(
//         color: AppColors.orange,
//         borderRadius: BorderRadius.circular(30),
//       ),
//       child: Text(label, style: AppText.chip),
//     );
//   }
// }
