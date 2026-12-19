import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ink,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.of(context).maybePop(),
        child: const SizedBox(
          width: 39,
          height: 39,
          child: Icon(Icons.chevron_left, color: Colors.white, size: 26),
        ),
      ),
    );
  }
}