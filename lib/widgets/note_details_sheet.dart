import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/content_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'primary_button.dart';

/// What the sheet hands back: the subject id (e.g. "math") and the set name.
typedef NoteDetails = ({String subjectId, String name});

/// Slides up and asks which subject the notes belong to and what to call the set.
/// Returns null if the player dismisses it.
Future<NoteDetails?> showNoteDetailsSheet(
  BuildContext context, {
  required String suggestedName,
}) {
  return showModalBottomSheet<NoteDetails>(
    context: context,
    isScrollControlled: true, // lets the sheet rise above the keyboard
    backgroundColor: AppColors.beige,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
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

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider);
    final inputStyle = AppText.input.copyWith(fontSize: 16);

    return Padding(
      // Lifts the whole sheet above the keyboard when it opens.
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(35, 28, 35, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Almost there',
              style: AppText.title.copyWith(color: AppColors.ink),
            ),
            const SizedBox(height: 20),
            Text(
              'Which subject is this?',
              style: AppText.body.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 12),
            subjects.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) =>
                  Text('Could not load subjects.', style: AppText.body),
              data: (list) => Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final s in list)
                    _SubjectChoice(
                      label: s.name,
                      selected: s.id == _subjectId,
                      onTap: () => setState(() => _subjectId = s.id),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'What should we call it?',
              style: AppText.body.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              maxLength: 60, // the function rejects names over 60 characters
              onChanged: (_) => setState(() {}), // re-check the button
              textCapitalization: TextCapitalization.sentences,
              cursorColor: Colors.white,
              style: inputStyle.copyWith(color: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.slate,
                hintText: 'e.g. Chapter 3 notes',
                hintStyle: inputStyle.copyWith(color: AppColors.placeholder),
                counterText: '', // hide the "0/60" counter
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 28),
            PrimaryButton(
              label: 'Generate Quiz',
              maxWidth: 301,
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

/// One tappable subject. Orange when selected, slate otherwise.
class _SubjectChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SubjectChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.orange : AppColors.slate,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Text(
            label,
            style: AppText.chip.copyWith(
              color: selected ? AppColors.ink : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
