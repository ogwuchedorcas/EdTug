import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/core/models/question.dart';
import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';
import 'package:edtug/screens/match_setup_screen.dart';
import 'package:edtug/screens/online_create_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/mode_tile.dart';
import 'package:edtug/widgets/round_back_button.dart';
import 'package:flutter/material.dart';

/// Frame 05 Mode, used AFTER a topic is chosen (Study tab / Play / Your
/// Notes). It's a step in a journey, so it has a back button and no nav bar;
/// the header shows the chosen topic instead of the greeting.
class ModeScreen extends StatelessWidget {
  final Subject subject;
  final Topic topic;
  final List<Question>? questions; // set for an AI set from your notes

  const ModeScreen({
    super.key,
    required this.subject,
    required this.topic,
    this.questions,
  });

  bool get _isOwnSet => questions != null;

  void _setup(BuildContext context, MatchMode mode) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => MatchSetupScreen(
        subject: subject,
        topic: topic,
        mode: mode,
        questions: questions,
      ),
    ),
  );

  void _online(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          OnlineCreateScreen(initialSubject: subject, initialTopic: topic),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final maxWidth = AppLayout.menuMaxWidth(context);

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: Column(
          children: [
            // Sky header with the back button and the chosen topic.
            HeaderBand(
              color: AppColors.sky,
              radius: 40,
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                      child: Row(
                        children: [
                          const RoundBackButton(),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  topic.name,
                                  style: AppText.heading,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  subject.name,
                                  style: AppText.caption.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'How do you want to tug?',
                            style: AppText.subheading,
                          ),
                          const SizedBox(height: 24),
                          // No fixed heights: a fixed 80 px was shorter than
                          // the emoji + label + padding (the overflow).
                          ModeTile.friend(
                            onTap: () => _setup(context, MatchMode.local),
                          ),
                          const SizedBox(height: 12),
                          ModeTile.tugsy(
                            onTap: () => _setup(context, MatchMode.ai),
                          ),
                          // Private sets can't be played online yet
                          // (milestone B), so Online is only offered for
                          // built-in topics.
                          if (!_isOwnSet) ...[
                            const SizedBox(height: 12),
                            ModeTile.online(
                              onTap: () => _online(context),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
