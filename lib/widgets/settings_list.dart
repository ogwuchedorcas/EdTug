import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import 'chunky_card.dart';

/// v3 "Settings list": rows in one card, with thin lines between them.
class SettingsList extends StatelessWidget {
  final List<SettingsRow> rows;
  const SettingsList({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 2,
                  thickness: 2,
                  color: AppColors.borderSubtle,
                ),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// An emoji in a soft square, a title, a caption, and a chevron (or
/// [trailing], such as a switch).
class SettingsRow extends StatelessWidget {
  final String emoji;
  final Color color; // behind the emoji
  final String title;
  final String caption;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  const SettingsRow({
    super.key,
    required this.emoji,
    required this.color,
    required this.title,
    required this.caption,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: ExcludeSemantics(
                child: Text(emoji, style: const TextStyle(fontSize: 20)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.bodyStrong),
                  const SizedBox(height: 2),
                  Text(caption, style: AppText.caption),
                ],
              ),
            ),
            const SizedBox(width: 12),
            trailing ??
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 24,
                  color: AppColors.textPrimary,
                ),
          ],
        ),
      ),
    );
  }
}
