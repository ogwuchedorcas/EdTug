import 'dart:math';

import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:flutter/material.dart';

enum OptionState { idle, correct, wrong, reveal }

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

  @override
  Widget build(BuildContext context) {
    final Color? fill = switch (state) {
      OptionState.correct || OptionState.reveal => AppColors.green,
      OptionState.wrong => AppColors.wrong,
      OptionState.idle => null,
    };
    final textColor = fill == null ? AppColors.ink : Colors.white;

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: fill ?? Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.ink,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    letter,
                    style: const TextStyle(
                      fontFamily: AppText.fontFamily,
                      fontSize: 13,
                      color: Colors.white,
                      height: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: FitText(
                    text: label,
                    style: AppText.option.copyWith(color: textColor),
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ],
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
      color: AppColors.navy,
      onPressed: enabled ? () => onDigit(d) : null,
      child: Text(d, style: AppText.padKey),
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
        const SizedBox(height: 6),
        row([digit('4'), digit('5'), digit('6')]),
        const SizedBox(height: 6),
        row([digit('7'), digit('8'), digit('9')]),
        const SizedBox(height: 6),
        row([
          _PadKey(
            color: AppColors.green,
            onPressed: enabled ? onSubmit : null,
            child: const Icon(Icons.check, color: Colors.white, size: 26),
          ),
          digit('0'),
          _PadKey(
            color: AppColors.deleteKey,
            onPressed: enabled ? onBackspace : null,
            child: const Icon(
              Icons.backspace_outlined,
              color: AppColors.deleteKeyText,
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
  final VoidCallback? onPressed; // null = disabled

  const _PadKey({required this.color, required this.child, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(5),
        child: InkWell(
          borderRadius: BorderRadius.circular(5),
          onTap: onPressed,
          child: Center(child: child),
        ),
      ),
    );
  }
}