import 'package:flutter/material.dart';

import '../theme/app_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import 'sky_header.dart';

/// A page with the coloured header, a part that scrolls, and optional buttons
/// that stay at the bottom.
class HeaderPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Color headerColor;
  final List<Widget> children;
  final List<Widget> footer;

  const HeaderPage({
    super.key,
    required this.title,
    this.subtitle,
    this.headerColor = AppColors.sky,
    required this.children,
    this.footer = const [],
  });

  @override
  Widget build(BuildContext context) {
    final maxWidth = AppLayout.menuMaxWidth(context);
    Widget column(List<Widget> items) => Center(
      // Only as tall as its content, so it doesn't push the rest away.
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: items,
          ),
        ),
      ),
    );

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: Column(
          children: [
            SkyHeader(title: title, subtitle: subtitle, color: headerColor),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: column(children),
              ),
            ),
            if (footer.isNotEmpty)
              SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 24),
                child: column(footer),
              ),
          ],
        ),
      ),
    );
  }
}
