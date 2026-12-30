import 'package:flutter/material.dart';

/// Google's own "Sign in with Google" button (light, Android), unchanged from
/// their official pack. Google's branding rules fix its logo, font, colours
/// and proportions, so only its size may change: don't restyle it to match
/// the app. https://developers.google.com/identity/branding-guidelines
class GoogleButton extends StatelessWidget {
  final VoidCallback? onTap; // null = greyed out, ignores taps

  const GoogleButton({super.key, required this.onTap});

  static const double _height = 56;
  static const double _width = _height * 180 / 40; // the pack's proportions
  static const double _radius = _height * 4 / 40;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: 'Sign in with Google',
      child: Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: Material(
          type: MaterialType.transparency,
          child: Ink.image(
            image: const AssetImage('assets/images/google_sign_in_light.png'),
            width: _width,
            height: _height,
            fit: BoxFit.contain,
            child: InkWell(
              borderRadius: BorderRadius.circular(_radius),
              onTap: onTap,
            ),
          ),
        ),
      ),
    );
  }
}

/// Google's "G", to show which kind of account is signed in.
class GoogleMark extends StatelessWidget {
  final double size;
  const GoogleMark({super.key, required this.size});

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/google_g.jpg',
    width: size,
    height: size,
    cacheWidth: 128, // the file is much bigger than we ever show it
    excludeFromSemantics: true,
  );
}
