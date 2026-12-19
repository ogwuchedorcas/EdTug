import 'package:flutter/material.dart';

/// Every colour in the app lives here, so a change is made in one place.
class AppColors {
  AppColors._(); // not meant to be instantiated

    // ── EdTug v3 colours, named by their job ─────────────────────────
  // Old names below stay until every screen has moved to these.

  // Backgrounds and surfaces
  static const canvas = Color(0xFFF4E7DA); // bg/canvas: menu background
  static const canvasAlt = Color(0xFFEADBCB); // bg/canvas-alt
  static const surface = Color(0xFFFFFFFF); // surface/default: cards
  static const surfaceSubtle = Color(0xFFFBF4EC); // surface/subtle
  static const surfaceInverse = Color(0xFF1E2A44); // surface/inverse: dark pills
  static const gameBg = Color(0xFF22345A); // game/bg: match background
  static const gameBgLight = Color(0xFF2E4573); // game/bg-light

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

  // Fun (decorations, Home tiles)
  static const sun = Color(0xFFFFC93C); // fun/sun
  static const sunSoft = Color(0xFFFFF2C6); // fun/sun-soft
  static const berry = Color(0xFFFF5C8A); // fun/berry
  static const sky = Color(0xFF4FB8F5); // fun/sky
  static const grass = Color(0xFF4CBF3F); // fun/grass
  static const grape = Color(0xFF8B5CF6); // fun/grape
  static const grapeSoft = Color(0xFFEEE6FF); // fun/grape-soft

  // Subjects
  static const subjectMath = Color(0xFFF2782E); // subject/math
  static const subjectScience = Color(0xFF1F9D63); // subject/science
  static const subjectLanguage = Color(0xFF7C4DDB); // subject/language


  

  static const beige = Color(0xFFEEDACB); // menu background
  static const navy = Color(0xFF284265); // gameplay background, buttons
  static const navyShadow = Color(0xFF162E4E); // button's solid shadow
  static const ink = Color(0xFF10172C); // headings, dark pills, back button
  static const label = Color(0xFF131D3A); // titles and labels
  static const slate = Color(0xFF40434B); // cards, muted text, slider track
  static const orange = Color(0xFFFFA630); // badges, selection
  static const placeholder = Color(0xFF8B8B8B); // input hint text
  static const deleteKey = Color(0xFFFFD9DE); // number pad delete key
  static const deleteKeyText = Color(0xFF620000);

  static const coral = Color(0xFFFF6172); // Player 1 header (estimated)
  static const violet = Color(0xFF6B5CFF); // Player 2 header (estimated)
  static const green = Color(0xFF3FCB6B); // correct answers (estimated)
  static const wrong = Color(0xFFE5484D); // wrong answers (my choice)
  static const rope = Color(0xFF8B5E3C); // placeholder rope
  static const flag = Color(0xFFE53935); // placeholder flag

  static const playPill = Color(0xFFFFE3B0);
  static const playPillText = Color(0xFF241C14);

  /// "#FFA630" -> Color. Falls back to navy if the text isn't valid.
  static Color fromHex(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    final value = cleaned.length == 6
        ? int.tryParse('FF$cleaned', radix: 16)
        : null;
    return value == null ? navy : Color(value);
  }

  static const mutedText = Color(0xFF5A5F73);
  static const statText = Color(0xFF2B324A);
  static const peach = Color(0xFFFBD5B8);
  static const peachShadow = Color(0xFFB7835D);
  static const cardGreen = Color(0xFF388030); // "Ready to pull ahead" card
}
