import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/app_chip.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/round_back_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/player_profile.dart';
import '../providers/profile_providers.dart';

/// Frame 03 Player setup: name, avatar and age group.
class PlayerSetupScreen extends ConsumerStatefulWidget {
  final bool showBackButton;
  const PlayerSetupScreen({super.key, this.showBackButton = true});

  @override
  ConsumerState<PlayerSetupScreen> createState() => _PlayerSetupScreenState();
}

class _PlayerSetupScreenState extends ConsumerState<PlayerSetupScreen> {
  final _name = TextEditingController();
  int _avatarIndex = 0;
  AgeBracket _age = AgeBracket.kids; // frame 03 shows 7–11 selected

  // Frame height of the sky-blue band at the top (it sits behind the status
  // bar, back button and header).
  static const double _bandHeight = 226;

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
    final maxWidth = AppLayout.menuMaxWidth(context);

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: Stack(
          children: [
            // Header band, in front of the decor but behind the content.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: _bandHeight,
              child: const HeaderBand(color: AppColors.sky),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: SingleChildScrollView(child: _form())),
                        const SizedBox(height: 16),
                        PrimaryButton(
                          label: 'Continue',
                          onPressed: _valid ? _save : null,
                          maxWidth: double.infinity,
                        ),
                        const SizedBox(height: 32),
                      ],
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

  Widget _form() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        if (widget.showBackButton) ...[
          const RoundBackButton(),
          const SizedBox(height: 24),
        ] else
          const SizedBox(height: 40),
        // Header
        const Text('Pick your player', style: AppText.title),
        const SizedBox(height: 6),
        const Text(
          'This is how friends will see you when you tug.',
          style: AppText.body,
        ),
        const SizedBox(height: 22 + 24),
        // Name (v3 "Text Field")
        const Text('Your name', style: AppText.label),
        const SizedBox(height: 8),
        TextField(
          controller: _name,
          maxLength: 16,
          textCapitalization: TextCapitalization.words,
          style: AppText.body,
          cursorColor: AppColors.brandPrimary,
          decoration: InputDecoration(
            hintText: 'e.g. Dokie',
            hintStyle: AppText.body.copyWith(color: AppColors.textDisabled),
            counterText: '',
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(
                color: AppColors.borderSubtle,
                width: 2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(
                color: AppColors.brandPrimary,
                width: 3,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        // Avatar picker
        const Text('Choose an avatar', style: AppText.label),
        const SizedBox(height: 12),
        Center(
          child: ConstrainedBox(
            // Frame: 325 px wide, so the eight avatars make two rows of four.
            constraints: const BoxConstraints(maxWidth: 325),
            child: AvatarPicker(
              selectedIndex: _avatarIndex,
              onChanged: (i) => setState(() => _avatarIndex = i),
            ),
          ),
        ),
        const SizedBox(height: 24),
        // Age group
        const Text('Age group', style: AppText.label),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            for (final b in AgeBracket.values)
              AppChip(
                label: b.label.replaceAll('-', '–'),
                selected: b == _age,
                onTap: () => setState(() => _age = b),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'We use this for informational purposes only.',
          style: AppText.caption,
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
