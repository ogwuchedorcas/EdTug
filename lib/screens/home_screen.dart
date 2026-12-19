import 'dart:math';

import 'package:edtug/core/services/auth_service.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/screens/mode_screen.dart';
import 'package:edtug/screens/sign_in_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/google_sign_in_flow.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:edtug/widgets/secondary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/profile_providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _facts = [
    'Octopuses have three hearts.',
    'Bananas are berries, but strawberries are not.',
    'Venus is hotter than Mercury, even though Mercury is closer to the Sun.',
    'A group of flamingos is called a flamboyance.',
    'The equals sign was invented in 1557 by Robert Recorde, who was tired '
        'of writing "is equal to".',
  ];

  bool _busy = false;

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _google() async {
    if (_busy) return; // ignore double taps
    _busy = true;
    try {
      final result = await continueWithGoogleFlow(context, ref);
      if (!mounted) return;
      switch (result) {
        case GoogleAuthResult.cancelled:
          return; // stay on the sign-in page
        case GoogleAuthResult.linked:
          Navigator.of(context).pop(); // close the sign-in page
          _snack('Progress saved');
        case GoogleAuthResult.signedInToExisting:
          Navigator.of(context).pop();
          _snack('Welcome back!');
      }
    } catch (e) {
      debugPrint('Google sign-in failed: $e');
      if (mounted) _snack('Could not sign in. Please try again.');
    } finally {
      _busy = false;
    }
  }

  // Picked once per visit, not on every rebuild.
  late final String _fact = _facts[Random().nextInt(_facts.length)];

  @override
  Widget build(BuildContext context) {
    final me = ref
        .watch(profileProvider)
        .when(data: (p) => p, loading: () => null, error: (_, __) => null);
    final avatar = me == null
        ? AvatarPicker.options.first
        : AvatarPicker.byId(me.avatarId);

    final showSave = ref.watch(isAnonymousProvider) && me != null;

    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.decor,
        showBackButton: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 48),
              Row(
                children: [
                  Container(
                    width: 75,
                    height: 75,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: avatar.color,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      avatar.emoji,
                      style: const TextStyle(fontSize: 36),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Text(
                      'Hey, ${me?.nickname ?? 'there'}!',
                      style: AppText.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              const SizedBox(height: 40),
              _FactCard(fact: _fact),
              const SizedBox(height: 56),
              _PlayCard(
                onPlay: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ModeScreen()),
                ),
              ),
              const SizedBox(height: 32),
              if (showSave) ...[
                const SizedBox(height: 24),
                _SaveProgressCard(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          SignInScreen(showBackButton: true, onGoogle: _google),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveProgressCard extends StatelessWidget {
  final VoidCallback onTap;
  const _SaveProgressCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.slate,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Keep your progress safe',
            style: AppText.title.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 5),
          Text(
            'Link a Google account to get your profile back on a new phone.',
            style: AppText.body.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 18),
          SecondaryButton(label: 'Save my progress', onPressed: onTap),
        ],
      ),
    );
  }
}

class _FactCard extends StatelessWidget {
  final String fact;
  const _FactCard({required this.fact});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      // Drawn over the card, so the dashes sit on top of the fill.
      foregroundPainter: const _DashedBorderPainter(
        color: AppColors.orange,
        radius: 25,
        strokeWidth: 2,
      ),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 218),
        padding: const EdgeInsets.fromLTRB(16, 44, 36, 32),
        decoration: BoxDecoration(
          color: AppColors.slate,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('🧠', style: TextStyle(fontSize: 26)),
                const SizedBox(width: 8),
                Text(
                  'Did you know?',
                  style: AppText.title.copyWith(color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(left: 21),
              child: Text(
                '“$fact”',
                style: AppText.body.copyWith(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayCard extends StatelessWidget {
  final VoidCallback onPlay;
  const _PlayCard({required this.onPlay});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(37, 27, 29, 23),
      decoration: BoxDecoration(
        color: AppColors.cardGreen,
        borderRadius: BorderRadius.circular(20),
        // A solid (unblurred) shadow, like the buttons.
        boxShadow: const [
          BoxShadow(color: Color(0xB8000000), offset: Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ready to pull ahead?',
            style: AppText.title.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 5),
          Text(
            'Every correct answer pulls the rope your way.',
            style: AppText.body.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 26),
          PrimaryButton(label: 'Start a tug', onPressed: onPlay),
        ],
      ),
    );
  }
}

/// Draws a dashed rounded-rectangle outline (Flutter has none built in).
class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double strokeWidth;
  final double dash;
  final double gap;

  const _DashedBorderPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
    // ignore: unused_element_parameter
    this.dash = 6,
    // ignore: unused_element_parameter
    this.gap = 4,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    // Inset by half the stroke so the line stays inside the card's edge.
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(strokeWidth / 2),
          Radius.circular(radius),
        ),
      );

    // Walk along the outline, drawing a short piece, skipping a gap, repeating.
    for (final metric in outline.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + dash), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.dash != dash ||
      old.gap != gap;
}
