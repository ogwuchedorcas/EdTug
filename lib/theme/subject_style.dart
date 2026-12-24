import 'package:flutter/material.dart';

import '../core/models/subject.dart';
import 'app_colors.dart';
import 'app_layout.dart';

/// How each subject looks: its v3 colour and its icon picture.
class SubjectStyle {
  SubjectStyle._();

  /// v3 subject colours; anything unknown uses the colour from the content.
  static Color colorFor(Subject s) => switch (s.id) {
    'math' => AppColors.subjectMath,
    'science' => AppColors.subjectScience,
    'language_arts' => AppColors.subjectLanguage,
    _ => AppColors.fromHex(s.colorHex),
  };

  static Color colorForId(String id) => switch (id) {
    'math' => AppColors.subjectMath,
    'science' => AppColors.subjectScience,
    'language_arts' => AppColors.subjectLanguage,
    _ => AppColors.brandPrimary,
  };

  static const _emoji = {
    'math': '➗',
    'science': '⚛️',
    'language_arts': '📖',
  };

  /// The subject's picture (exported from Figma as
  /// assets/images/subject_<iconKey>.png). Until the file exists, an emoji
  /// stands in, so the layout never has a hole.
  static Widget icon(String iconKey, {double size = 48}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          'assets/images/subject_$iconKey.png',
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => Center(
            child: Text(
              _emoji[iconKey] ?? '📚',
              style: TextStyle(fontSize: size * 0.6),
            ),
          ),
        ),
      ),
    );
  }
}
