import 'dart:math';

import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

class WelcomeScreen extends StatelessWidget {
  final VoidCallback onStart;
  final VoidCallback onHaveAccount;

  const WelcomeScreen({
    super.key,
    required this.onStart,
    required this.onHaveAccount,
  });

  static const _mascotSize = 110.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    final h = mq.size.height;

    // Where the mascot's centre sits on screen. Capped so tablets don't push
    // the content off the bottom.
    final scale = min(max(w / 440, h / 956), 1.1);
    final centerY = 235 * scale;
    final top = max(0.0, centerY - mq.padding.top - _mascotSize / 2);

    // Distance from the centre to the farthest corner. A square this far out
    // in every direction covers the whole screen.
    final dy = max(centerY, h - centerY);
    final reach = sqrt((w / 2) * (w / 2) + dy * dy);

    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.welcome,
        underlay: Positioned(
          left: w / 2 - reach,
          top: centerY - reach,
          width: reach * 2,
          height: reach * 2,
          child: RepaintBoundary(
            child: SvgPicture.asset(
              'assets/images/sunburst.svg',
              fit: BoxFit.cover,
            ),
          ),
        ),
        showBackButton: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(height: top),
              Container(
                width: _mascotSize,
                height: _mascotSize,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFFD8F0E4),
                  shape: BoxShape.circle,
                ),
                // Placeholder until the Tugsy art is exported.
                child: const Text('🤖', style: TextStyle(fontSize: 52)),
              ),
              const SizedBox(height: 63),
              Text('EDTug', style: AppText.heading.copyWith(fontSize: 48)),
              const SizedBox(height: 12),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 29),
                child: Text(
                  'Answer questions correctly to pull the rope your way. '
                  'Study meets tug-of-war',
                  textAlign: TextAlign.center,
                  style: AppText.body,
                ),
              ),
              const SizedBox(height: 58),
              SizedBox(
                width: 301,
                child: PrimaryButton(label: 'Let\'s play', onPressed: onStart),
              ),
              const SizedBox(height: 47),
              TextButton(
                onPressed: onHaveAccount,
                child: const Text(
                  'I already have an account',
                  style: AppText.underlinedText,
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
