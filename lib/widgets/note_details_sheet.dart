import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/subject.dart';
import '../providers/content_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import 'app_chip.dart';
import 'primary_button.dart';

/// What the sheet hands back: the subject id (e.g. "math") and the set name.
typedef NoteDetails = ({String subjectId, String name});

/// Frame 16 "Set up your quiz", as a sheet: which subject the notes belong to
/// and what to call the set. (The frame's question count, difficulty and
/// question type aren't options: the server decides those.)
/// Returns null if the player dismisses it.
Future<NoteDetails?> showNoteDetailsSheet(
  BuildContext context, {
  required String suggestedName,
}) {
  return showModalBottomSheet<NoteDetails>(
    context: context,
    isScrollControlled: true, // lets the sheet rise above the keyboard
    backgroundColor: AppColors.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _NoteDetailsSheet(suggestedName: suggestedName),
  );
}

class _NoteDetailsSheet extends ConsumerStatefulWidget {
  final String suggestedName;
  const _NoteDetailsSheet({required this.suggestedName});

  @override
  ConsumerState<_NoteDetailsSheet> createState() => _NoteDetailsSheetState();
}

class _NoteDetailsSheetState extends ConsumerState<_NoteDetailsSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.suggestedName,
  );
  String? _subjectId; // null until the player chooses

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _ready => _subjectId != null && _name.text.trim().isNotEmpty;

  Widget _chips(List<Subject> subjects) => Wrap(
    spacing: 10,
    runSpacing: 6,
    children: [
      for (final s in [...subjects, Subject.other])
        AppChip(
          label: s.name,
          selected: s.id == _subjectId,
          onTap: () => setState(() => _subjectId = s.id),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider);

    return Padding(
      // Lifts the whole sheet above the keyboard when it opens.
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Set up your quiz', style: AppText.heading),
            const SizedBox(height: 4),
            const Text(
              'Tell Tugsy what these notes are about.',
              style: AppText.bodyMuted,
            ),
            const SizedBox(height: 20),
            const Text('Subject', style: AppText.label),
            const SizedBox(height: 10),
            subjects.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Could not load subjects.',
                    style: AppText.bodyMuted,
                  ),
                  const SizedBox(height: 6),
                  _chips(const []), // "Other" always works
                ],
              ),
              data: _chips,
            ),
            const SizedBox(height: 16),
            const Text('Quiz name', style: AppText.label),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              maxLength: 60, // the function rejects names over 60 characters
              onChanged: (_) => setState(() {}), // re-check the button
              textCapitalization: TextCapitalization.sentences,
              cursorColor: AppColors.brandPrimary,
              style: AppText.body,
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.surface,
                hintText: 'e.g. Chapter 3 notes',
                hintStyle: AppText.body.copyWith(color: AppColors.textDisabled),
                counterText: '', // hide the "0/60" counter
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  borderSide: const BorderSide(
                    color: AppColors.borderSubtle,
                    width: 2,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  borderSide: const BorderSide(
                    color: AppColors.brandPrimary,
                    width: 3,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Generate questions',
              maxWidth: double.infinity,
              onPressed: _ready
                  ? () => Navigator.pop<NoteDetails>(context, (
                      subjectId: _subjectId!,
                      name: _name.text.trim(),
                    ))
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
