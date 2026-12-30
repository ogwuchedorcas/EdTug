import 'package:flutter/material.dart';

import 'app_dialog.dart';

/// Every Tug+ button opens this until the paid plan exists.
Future<void> showTugPlusSoon(BuildContext context) => showAppNotice(
  context,
  title: 'Tug+ is coming soon',
  message: 'More AI quizzes and extra avatars are on the way.',
);
