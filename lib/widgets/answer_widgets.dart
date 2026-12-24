import 'dart:math';

import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:flutter/material.dart';

/// idle = waiting for a tap; correct / wrong = the option the player
/// tapped; reveal = the right answer shown after a wrong tap; dimmed = the
/// other options while a result is showing (v3 "Dimmed").
enum OptionState { idle, correct, wrong, reveal, dimmed }

/// Text that wraps at the width it is given and, if it is still too tall for
/// its space, shrinks as one block until it fits. It never grows.
/// The parent must give it a limited height (for example a ConstrainedBox).
class FitText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final TextAlign textAlign;
  final Alignment alignment;

  const FitText({
    super.key,
    required this.text,
    required this.style,
    this.textAlign = TextAlign.start,
    this.alignment = Alignment.topLeft,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: SizedBox(
          width: constraints.maxWidth, // wrap here first, then shrink
          child: Text(text, style: style, textAlign: textAlign),
        ),
      ),
    );
  }
}

/// Plays the left-right shake once, fading out.
class Shake extends StatelessWidget {
  final Widget child;
  const Shake({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 400),
      builder: (context, t, child) => Transform.translate(
        offset: Offset(sin(t * pi * 6) * 10 * (1 - t), 0),
        child: child,
      ),
      child: child,
    );
  }
}

class OptionRow extends StatelessWidget {
  final String letter;
  final String label;
  final OptionState state;
  final VoidCallback? onPressed;

  const OptionRow({
    super.key,
    required this.letter,
    required this.label,
    required this.state,
    this.onPressed,
  });

  /// v3 letter-badge colours: A sky, B berry, C grass, D sun.
  static Color _letterColor(String letter) => switch (letter) {
    'A' => AppColors.sky,
    'B' => AppColors.berry,
    'C' => AppColors.grass,
    'D' => AppColors.sun,
    _ => AppColors.accentSoft,
  };

  @override
  Widget build(BuildContext context) {
    // v3 "Answer Button". Idle letters each have their own colour
    // (A sky, B berry, C grass, D sun) with dark text; Correct / Incorrect
    // turn the badge green / red with white text. A revealed right answer
    // uses the Correct look (plus a pulse below).
    final (
      Color fill,
      Color border,
      double borderWidth,
      Color badge,
      Color letterColor,
      Color textColor,
    ) = switch (state) {
      OptionState.correct || OptionState.reveal => (
        AppColors.successSoft,
        AppColors.success,
        3.0,
        AppColors.success,
        AppColors.textInverse,
        AppColors.textPrimary,
      ),
      OptionState.wrong => (
        AppColors.errorSoft,
        AppColors.error,
        3.0,
        AppColors.error,
        AppColors.textInverse,
        AppColors.textPrimary,
      ),
      OptionState.dimmed => (
        AppColors.canvasAlt,
        AppColors.borderSubtle,
        2.0,
        AppColors.textDisabled,
        AppColors.textInverse,
        AppColors.textDisabled,
      ),
      OptionState.idle => (
        AppColors.surface,
        AppColors.borderSubtle,
        2.0,
        _letterColor(letter),
        AppColors.textPrimary,
        AppColors.textPrimary,
      ),
    };
    final IconData? mark = switch (state) {
      OptionState.correct || OptionState.reveal => Icons.check_rounded,
      OptionState.wrong => Icons.close_rounded,
      OptionState.idle || OptionState.dimmed => null,
    };
    final dimmed = state == OptionState.dimmed;

    final row = Padding(
      // Room below for the 4 px chunky shadow.
      padding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Container(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: border, width: borderWidth),
          boxShadow: dimmed ? null : AppShadows.chunky,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 16, 6),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: badge,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      letter,
                      style: AppText.label.copyWith(
                        color: letterColor,
                        height: 1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FitText(
                      text: label,
                      style: AppText.bodyStrong.copyWith(color: textColor),
                      alignment: Alignment.centerLeft,
                    ),
                  ),
                  if (mark != null) ...[
                    const SizedBox(width: 8),
                    Icon(mark, color: border, size: 22),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // Wrong answer: shake. Revealed right answer: a quick pulse.
    if (state == OptionState.wrong) return Shake(child: row);

    if (state == OptionState.reveal) {
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 400),
        builder: (context, t, child) =>
            Transform.scale(scale: 1 + sin(t * pi) * 0.06, child: child),
        child: row,
      );
    }

    return row;
  }
}

class NumberPad extends StatelessWidget {
  final bool enabled;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;

  const NumberPad({
    super.key,
    required this.enabled,
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    Widget digit(String d) => _PadKey(
      color: AppColors.brandPrimary,
      onPressed: enabled ? () => onDigit(d) : null,
      child: Text(d, style: AppText.headingInverse),
    );

    // One row of keys, 10px apart, each stretched to share the width.
    Widget row(List<Widget> keys) => Expanded(
      child: Row(
        children: [
          for (var i = 0; i < keys.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: keys[i]),
          ],
        ],
      ),
    );

    return Column(
      children: [
        row([digit('1'), digit('2'), digit('3')]),
        const SizedBox(height: 8),
        row([digit('4'), digit('5'), digit('6')]),
        const SizedBox(height: 8),
        row([digit('7'), digit('8'), digit('9')]),
        const SizedBox(height: 8),
        row([
          _PadKey(
            color: AppColors.success,
            onPressed: enabled ? onSubmit : null,
            child: const Icon(
              Icons.check_rounded,
              color: AppColors.textInverse,
              size: 26,
            ),
          ),
          digit('0'),
          _PadKey(
            color: AppColors.surfaceSubtle,
            outlined: true,
            onPressed: enabled ? onBackspace : null,
            child: const Icon(
              Icons.backspace_outlined,
              color: AppColors.textPrimary,
              size: 22,
            ),
          ),
        ]),
      ],
    );
  }
}

class _PadKey extends StatelessWidget {
  final Color color;
  final Widget child;
  final bool outlined; // the Delete key has a dark outline
  final VoidCallback? onPressed; // null = disabled

  const _PadKey({
    required this.color,
    required this.child,
    this.outlined = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    // v3 "Keypad Key": radius sm, chunky shadow.
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4), // room for the shadow
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: outlined
              ? Border.all(color: AppColors.borderStrong, width: 2)
              : null,
          boxShadow: AppShadows.chunky,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: onPressed,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
