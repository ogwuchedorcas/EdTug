import 'package:flutter/material.dart';

/// Every colour in the app lives here, so a change is made in one place.
/// Names describe each colour's JOB (from the Figma "EdTug v3" variables),
/// not what it looks like. The comment holds the Figma variable name.
class AppColors {
  AppColors._(); // not meant to be instantiated

  // Backgrounds and surfaces
  static const canvas = Color(0xFFF4E7DA); // bg/canvas: menu background
  static const canvasAlt = Color(0xFFEADBCB); // bg/canvas-alt
  static const surface = Color(0xFFFFFFFF); // surface/default: cards
  static const surfaceSubtle = Color(0xFFFBF4EC); // surface/subtle
  static const surfaceInverse = Color(
    0xFF1E2A44,
  ); // surface/inverse: dark pills
  static const gameBg = Color(0xFF22345A); // game/bg: match background
  static const gameBgLight = Color(0xFF2E4573); // game/bg-light
  static const stageGlow = Color(0x12FFFFFF); // each ring of the match's glow

  // Text
  static const textPrimary = Color(0xFF1E2A44); // text/primary
  static const textSecondary = Color(0xFF4A5068); // text/secondary
  static const textDisabled = Color(0xFF8C8FA0); // text/disabled
  static const textInverse = Color(0xFFFFFFFF); // text/inverse: on dark

  // Borders (the dark outline on every chunky card)
  static const borderStrong = Color(0xFF1E2A44); // border/strong
  static const borderSubtle = Color(0xFFD9C8B6); // border/subtle

  // Brand
  static const brandPrimary = Color(0xFF24406B); // brand/primary
  static const accent = Color(0xFFFFB23F); // brand/accent
  static const accentSoft = Color(0xFFFFE7C2); // brand/accent-soft

  // Players
  static const playerOne = Color(0xFFE14B57); // player/one
  static const playerOneSoft = Color(0xFFFDE1E3); // player/one-soft
  static const playerTwo = Color(0xFF4F4FD9); // player/two
  static const playerTwoSoft = Color(0xFFE2E2FB); // player/two-soft

  // Feedback
  static const success = Color(0xFF1F7A4D); // feedback/success
  static const successSoft = Color(0xFFD6F2E2); // feedback/success-soft
  static const error = Color(0xFFB42318); // feedback/error
  static const errorSoft = Color(0xFFFCDCD8); // feedback/error-soft
  static const warning = Color(0xFF8A5300); // feedback/warning
  static const warningSoft = Color(0xFFFFEBC9); // feedback/warning-soft

  // Fun (decorations, Home tiles, the main yellow button)
  static const sun = Color(0xFFFFC93C); // fun/sun
  static const sunSoft = Color(0xFFFFF2C6); // fun/sun-soft
  static const berry = Color(0xFFFF5C8A); // fun/berry
  static const berrySoft = Color(0xFFFFE0EA); // fun/berry-soft
  static const sky = Color(0xFF4FB8F5); // fun/sky
  static const skySoft = Color(0xFFDDF2FF); // fun/sky-soft
  static const grass = Color(0xFF4CBF3F); // fun/grass
  static const grassSoft = Color(0xFFDDF5D6); // fun/grass-soft
  static const grape = Color(0xFF8B5CF6); // fun/grape
  static const grapeSoft = Color(0xFFEEE6FF); // fun/grape-soft

  // Subjects
  static const subjectMath = Color(0xFFF2782E); // subject/math
  static const subjectScience = Color(0xFF1F9D63); // subject/science
  static const subjectLanguage = Color(0xFF7C4DDB); // subject/language

  /// "#FFA630" -> Color. Falls back to brandPrimary if the text isn't valid.
  static Color fromHex(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    final value = cleaned.length == 6
        ? int.tryParse('FF$cleaned', radix: 16)
        : null;
    return value == null ? brandPrimary : Color(value);
  }
}
