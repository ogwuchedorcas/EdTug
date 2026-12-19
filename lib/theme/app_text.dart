import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppText {
  AppText._();

  static const fontFamily = 'ADLaM Display';

  static const heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24,
    color: AppColors.ink,
  );
  static const title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    color: AppColors.label,
  );
  static const label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    color: AppColors.label,
  );
  static const underlinedText = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    color: AppColors.label,
    decoration: TextDecoration.underline,
    decorationThickness: 2.0,
  );
  static const body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    color: AppColors.slate,
  );
  static const onDark = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    color: Colors.white,
  );
  static const button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    color: Colors.white,
  );
  static const chip = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    color: Colors.white,
  );
  static const cardName = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    color: Colors.white,
  );
  static const cardCaption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    color: Colors.white,
  );

  /// Text typed into inputs. The design uses Arial; Roboto is the Android equivalent.
  static const input = TextStyle(
    fontFamily: 'Roboto',
    fontSize: 20,
    color: AppColors.label,
  );

  static const cardHeader = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    color: AppColors.ink,
  );
  static const question = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    color: AppColors.ink,
  );
  static const option = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    color: AppColors.ink,
  );
  static const score = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    color: Colors.white,
  );
  static const scoreName = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    color: Colors.white,
  );
  static const clock = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    color: Colors.black,
  );
  static const padKey = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    color: Colors.white,
  );
  static const typedQuestion = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24,
    color: AppColors.navy,
  );
  static const sectionTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    color: AppColors.slate,
  );
  static const topicName = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    color: Colors.white,
    letterSpacing: -0.8,
  );
  static const pill = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    color: AppColors.playPillText,
    letterSpacing: -0.64,
  );
  static const headerTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    color: Colors.white,
    letterSpacing: -1.28,
  );
  static const resultSubtitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    color: AppColors.mutedText,
  );
  static const bigNumber = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    color: AppColors.ink,
  );
  static const statBig = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    color: AppColors.statText,
  );
  static const stat = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    color: AppColors.statText,
  );
}

/// EdTug v3 text styles (Figma "EdTug/..." styles), all in Nunito.
/// `height` is the line height as a multiple of the font size.
/// Screens move here from AppText one by one; AppText is deleted after.
class AppType {
  AppType._();

  static const fontFamily = 'Nunito';

  static const display = TextStyle(
    fontFamily: fontFamily,
    fontSize: 40,
    fontWeight: FontWeight.w900,
    height: 1.15,
    color: AppColors.textPrimary,
  );
  static const title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: FontWeight.w800,
    height: 1.2,
    color: AppColors.textPrimary,
  );
  static const heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w800,
    height: 1.25,
    color: AppColors.textPrimary,
  );
  static const subheading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.3,
    color: AppColors.textPrimary,
  );
  static const body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: AppColors.textPrimary,
  );
  static const bodyStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w800,
    height: 1.4,
    color: AppColors.textPrimary,
  );
  static const label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.3,
    color: AppColors.textPrimary,
  );
  static const caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: AppColors.textSecondary,
  );
  static const score = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w900,
    height: 1.1,
    color: AppColors.textPrimary,
  );
}
