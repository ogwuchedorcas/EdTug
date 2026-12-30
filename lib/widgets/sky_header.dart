import 'package:edtug/theme/app_background.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import 'round_back_button.dart';

/// The v3 coloured header band used on many screens: rounded at the bottom,
/// with the back button, a title and a line of text.
class SkyHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Color color;
  final bool showBack;
  final VoidCallback? onTitleLongPress; // used for a debug shortcut

  const SkyHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.color = AppColors.sky,
    this.showBack = true,
    this.onTitleLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return HeaderBand(
      color: color,
      radius: 36,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: AppLayout.menuMaxWidth(context),
            ),
            // Full width, so a short title still starts at the left edge.
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showBack) ...[
                    const RoundBackButton(),
                    const SizedBox(height: 20),
                  ],
                  GestureDetector(
                    onLongPress: onTitleLongPress,
                    child: Text(title, style: AppText.title),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Text(subtitle!, style: AppText.body),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
