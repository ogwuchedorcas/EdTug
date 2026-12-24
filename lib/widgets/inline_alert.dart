import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';

enum AlertKind { info, error, success, warning }

/// v3 "Inline Alert": an icon, a bold title and a short message in a soft box.
/// Info is neutral; the other kinds tint the box and outline.
class InlineAlert extends StatelessWidget {
  final AlertKind kind;
  final String title;
  final String message;

  const InlineAlert({
    super.key,
    required this.title,
    required this.message,
    this.kind = AlertKind.info,
  });

  @override
  Widget build(BuildContext context) {
    final (Color fill, Color border, Color iconColor, IconData icon) =
        switch (kind) {
          AlertKind.info => (
            AppColors.surfaceSubtle,
            AppColors.borderSubtle,
            AppColors.textPrimary,
            Icons.info_outline_rounded,
          ),
          AlertKind.error => (
            AppColors.errorSoft,
            AppColors.error,
            AppColors.error,
            Icons.warning_amber_rounded,
          ),
          AlertKind.success => (
            AppColors.successSoft,
            AppColors.success,
            AppColors.success,
            Icons.check_rounded,
          ),
          AlertKind.warning => (
            AppColors.warningSoft,
            AppColors.warning,
            AppColors.warning,
            Icons.warning_amber_rounded,
          ),
        };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: border, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.label),
                const SizedBox(height: 2),
                Text(message, style: AppText.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
