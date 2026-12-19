import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/player_profile.dart';
import '../providers/profile_providers.dart';

class PlayerSetupScreen extends ConsumerStatefulWidget {
  const PlayerSetupScreen({super.key});

  @override
  ConsumerState<PlayerSetupScreen> createState() => _PlayerSetupScreenState();
}

class _PlayerSetupScreenState extends ConsumerState<PlayerSetupScreen> {
  final _name = TextEditingController();
  int _avatarIndex = 0;
  AgeBracket _age = AgeBracket.teens; // Figma shows 12-16 selected

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {})); // enables/disables the button
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _valid => _name.text.trim().isNotEmpty;

  Future<void> _save() async {
    if (!_valid) return;
    await ref
        .read(profileProvider.notifier)
        .save(
          PlayerProfile(
            nickname: _name.text.trim(),
            avatarId: AvatarPicker.options[_avatarIndex].id,
            ageBracket: _age,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.decor,
        showBackButton: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 40),
                    const Text('Pick your player', style: AppText.heading),
                    const SizedBox(height: 8),
                    const Text(
                      'This is how friends will see you when you tug.',
                      style: AppText.body,
                    ),
                    const SizedBox(height: 28),
                    const Text('Your name', style: AppText.label),
                    const SizedBox(height: 11),
                    TextField(
                      controller: _name,
                      maxLength: 16,
                      textCapitalization: TextCapitalization.words,
                      style: AppText.input,
                      decoration: InputDecoration(
                        hintText: 'e.g. Dokie',
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 21,
                          vertical: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Text('Choose an avatar', style: AppText.label),
                    const SizedBox(height: 16),
                    Center(
                      child: AvatarPicker(
                        selectedIndex: _avatarIndex,
                        onChanged: (i) => setState(() => _avatarIndex = i),
                        size: 100,
                        spacing: 24,
                        runSpacing: 28,
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Text('Age', style: AppText.label),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final b in AgeBracket.values) ...[
                          if (b != AgeBracket.values.first)
                            const SizedBox(width: 14),
                          Expanded(
                            child: _AgePill(
                              label: b.label.replaceAll('-', ' - '),
                              selected: b == _age,
                              onTap: () => setState(() => _age = b),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            PrimaryButton(
              label: 'Enter EDTug',
              onPressed: _valid ? _save : null,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _AgePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _AgePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 55,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF40434B),
          borderRadius: BorderRadius.circular(28),
          // Always 3px wide so selecting doesn't shift the layout.
          border: Border.all(
            color: selected ? const Color(0xFF3DD16F) : Colors.transparent,
            width: 3,
          ),
        ),
        child: Text(label, style: AppText.label.copyWith(color: Colors.white)),
      ),
    );
  }
}
