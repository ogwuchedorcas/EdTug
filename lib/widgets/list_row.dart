import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';

/// v3 "List Row": a white card with an icon, a title, a small caption and
/// either a chevron or a custom widget on the right (such as a Play pill).
class ListRow extends StatelessWidget {
  final Widget? leading; // usually a 48 px icon
  final String title;
  final String? caption;
  final Widget? footer; // under the caption, such as a small link
  final Widget? trailing; // null = chevron
  final VoidCallback? onTap;
  final EdgeInsets padding;

  const ListRow({
    super.key,
    this.leading,
    required this.title,
    this.caption,
    this.footer,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.fromLTRB(14, 12, 16, 12),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4), // room for the shadow
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderStrong, width: 2),
        boxShadow: AppShadows.chunky,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Padding(
            padding: padding,
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 14)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppText.subheading,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (caption != null) ...[
                        const SizedBox(height: 2),
                        Text(caption!, style: AppText.caption),
                      ],
                      ?footer,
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
        ),
      ),
    );
  }
}
