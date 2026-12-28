import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/core/services/auth_service.dart';
import 'package:edtug/debug/emulator_setup.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/screens/review_screen.dart';
import 'package:edtug/widgets/google_sign_in_flow.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/quiz_failure.dart';
import '../core/models/quiz_set.dart';
import '../data/fake_quiz_service.dart'; // TEMPORARY: debug scenario switch
import '../providers/quiz_providers.dart';
import '../theme/app_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/note_details_sheet.dart';
import '../widgets/primary_button.dart';
import '../theme/app_layout.dart';
import '../widgets/inline_alert.dart';
import '../widgets/secondary_button.dart';
import '../widgets/sky_header.dart';

import 'package:flutter_svg/svg.dart';

/// Which part of the journey the screen is showing (frames 13-17).
/// signIn = the "Sign in to use your notes" card (frame 14), shown BEFORE
/// uploading when the player is a guest.
enum _Phase { idle, signIn, generating, success, error }

/// Where the player pastes notes or picks a file, then watches it generate.
class UploadNotesScreen extends ConsumerStatefulWidget {
  final MatchMode? mode; // passed on to Review; null = ask later
  const UploadNotesScreen({super.key, required this.mode});

  @override
  ConsumerState<UploadNotesScreen> createState() => _UploadNotesScreenState();
}

class _UploadNotesScreenState extends ConsumerState<UploadNotesScreen> {
  /// Biggest file we let the player pick. The server enforces its own limit too.
  static const _maxFileBytes = 5 * 1024 * 1024;
  static const List<String> _allowedExtensions = ['pdf', 'docx', 'txt'];

  final _controller = TextEditingController();

  PlatformFile?
  _file; // the picked file (path only; bytes are read at send time)
  bool _picking = false; // true while the picker is open or copying the file
  bool _signingIn = false; //blocks double taps on the sign in button
  String? _fileError; // shown under the upload area until the player acts

  _Phase _phase = _Phase.idle;
  QuizFailure? _failure; // set when _phase is error
  GenerateResult? _result; // set when _phase is success
  NoteDetails? _details; // subject + name, kept for "Try again"

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      // One source at a time: typing removes a picked file.
      if (_controller.text.isNotEmpty) {
        _file = null;
        _fileError = null;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _hasText => _controller.text.trim().isNotEmpty;
  bool get _hasInput => _file != null || _hasText;

  void _say(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatSize(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  // ---------------------------------------------------------------- picking

  Future<void> _pickFile() async {
    setState(() {
      _picking = true; // the spinner shows immediately
      _fileError = null;
    });
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
      );
      if (!mounted || result == null) return; // cancelled

      final file = result.files.single;
      final ext = (file.extension ?? '').toLowerCase();

      if (!_allowedExtensions.contains(ext)) {
        setState(
          () => _fileError =
              'We can read PDF, Word (.docx) and text (.txt) files.',
        );
        return;
      }
      if (file.size > _maxFileBytes) {
        setState(
          () => _fileError =
              'This file is ${_formatSize(file.size)}. The limit is 5 MB. '
              'Try a smaller file, or paste the text instead.',
        );
        return;
      }
      if (file.path == null) {
        setState(
          () => _fileError = 'We could not open that file. Please try another.',
        );
        return;
      }
      _controller.clear(); // one source at a time: a file replaces typed text
      setState(() => _file = file);
    } catch (_) {
      if (mounted) {
        setState(
          () => _fileError = 'We could not open that file. Please try another.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  // ------------------------------------------------------------- generating

  /// TEMPORARY debug: long-press the title to cycle the fake's scenario.
  void _cycleScenario() {
    final fake = ref.read(fakeQuizServiceProvider);
    const all = FakeScenario.values;
    fake.scenario = all[(fake.scenario.index + 1) % all.length];
    _say('Fake scenario: ${fake.scenario.name}');
  }

  /// TEMPORARY debug (emulators only): sign in as the throwaway test user.
  Future<void> _debugSignInTestUser() async {
    try {
      await signInAsTestUser();
      if (!mounted) return;
      ref.invalidate(uidProvider); // the uid changed: retake the photos
      ref.invalidate(setsProvider);
      _say('Signed in as the emulator test user');
    } catch (e) {
      if (mounted) _say('Test sign-in failed: $e');
    }
  }

  /// The notes as bytes: the picked file's contents, or the typed text as UTF-8.
  Future<Uint8List> _readBytes() async {
    final file = _file;
    if (file == null) {
      return Uint8List.fromList(utf8.encode(_controller.text));
    }
    try {
      return await File(file.path!).readAsBytes();
    } on FileSystemException {
      throw const QuizFailure(
        QuizFailureKind.badNotes,
        'We could not open that file. Please pick it again.',
      );
    }
  }

  /// Step 1: guests sign in first; then ask which subject and what name,
  /// then generate.
  Future<void> _onGenerate() async {
    // (With the fake service the chosen scenario decides instead, so every
    // screen can be tested without signing in.)
    if (!useFakeQuiz && ref.read(isAnonymousProvider)) {
      setState(() => _phase = _Phase.signIn);
      return;
    }
    // Suggest a name: the file's name without its extension, or a default.
    final base = _file != null
        ? _file!.name.replaceFirst(RegExp(r'\.[^.]*$'), '')
        : 'Pasted notes';
    final suggested = base.length > 60 ? base.substring(0, 60) : base;

    final details = await showNoteDetailsSheet(
      context,
      suggestedName: suggested,
    );
    if (details == null || !mounted) return; // the player dismissed the sheet
    await _generate(details);
  }

  /// Step 2: the long wait. Shows the generating state, then success or error.
  Future<void> _generate(NoteDetails details) async {
    // Grab these NOW: the player may leave the screen during the wait, and
    // `ref` must not be used once the screen is gone.
    final service = ref.read(quizServiceProvider);
    final container = ProviderScope.containerOf(context, listen: false);

    setState(() {
      _phase = _Phase.generating;
      _failure = null;
      _details = details;
    });

    try {
      final bytes = await _readBytes();
      final result = await service.generate(
        fileBytes: bytes,
        subject: details.subjectId,
        setName: details.name,
      );
      // Refresh "Your Notes" even if the player already left this screen.
      container.invalidate(setsProvider);
      if (!mounted) return;
      setState(() {
        _phase = _Phase.success;
        _result = result;
      });
    } on QuizFailure catch (e) {
      if (!mounted) return;
      setState(() {
        // The server refused a guest: show the sign-in card.
        _phase = e.kind == QuizFailureKind.notSignedIn
            ? _Phase.signIn
            : _Phase.error;
        _failure = e;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.error;
        _failure = const QuizFailure(
          QuizFailureKind.unknown,
          'Something went wrong. Please try again.',
        );
      });
    }
  }

  void _reset({bool clearFile = false}) {
    setState(() {
      _phase = _Phase.idle;
      _failure = null;
      if (clearFile) _file = null;
    });
  }

  /// The error state's "Sign in with Google" button.
  Future<void> _signIn() async {
    if (_signingIn) return;

    // Already signed in with a real account? Google can't help here.
    if (!ref.read(isAnonymousProvider)) {
      _reset();
      await _onGenerate();
      return;
    }
    setState(() => _signingIn = true);
    try {
      final result = await continueWithGoogleFlow(context, ref);
      if (!mounted || result == GoogleAuthResult.cancelled) return;
      // Back to the normal state (the notes or file are still there) and
      // carry straight on to the quiz setup.
      _reset();
      await _onGenerate();
    } on ProfileRestoreException catch (e) {
      debugPrint('Profile restore failed: $e');
      if (!mounted) return;
      _reset(); // signed in, so the notes can be sent once back online
      _say('Signed in. We will load your profile when you are back online.');
    } catch (e) {
      debugPrint('Google sign-in failed: $e');
      if (mounted) _say('Could not sign in. Please try again.');
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  // ------------------------------------------------------------------ build

  /// "PDF" / "DOC" / "TXT" for the file badge; "TEXT" for pasted notes.
  String get _badge {
    final ext = (_file?.extension ?? '').toLowerCase();
    return switch (ext) {
      'pdf' => 'PDF',
      'docx' => 'DOC',
      'txt' => 'TXT',
      _ => 'TEXT',
    };
  }

  /// The source shown on the progress / error cards.
  (String, String) get _sourceLines => _file != null
      ? (_file!.name, _formatSize(_file!.size))
      : (
          _details?.name ?? 'Pasted notes',
          'Pasted notes · ${_controller.text.length} characters',
        );

  @override
  Widget build(BuildContext context) {
    final (String title, String subtitle) = switch (_phase) {
      _Phase.generating => (
        'Building your quiz…',
        'This usually takes under a minute. You can leave — your quiz '
            'will appear in My Notes.',
      ),
      _Phase.success => (
        'Your quiz is ready!',
        'Check the questions before you play.',
      ),
      _ => (
        'Turn notes into a tug quiz',
        'Paste your notes or upload a file — we\'ll write the questions.',
      ),
    };
    final maxWidth = AppLayout.menuMaxWidth(context);

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    SkyHeader(
                      title: title,
                      subtitle: subtitle,
                      // TEMPORARY debug: long-press the title.
                      onTitleLongPress: useFakeQuiz
                          ? _cycleScenario
                          : _debugSignInTestUser,
                    ),
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxWidth),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                          child: Column(
                            children: [
                              // TEMPORARY debug: pick what the fake does.
                              if (useFakeQuiz && _phase == _Phase.idle) ...[
                                _DebugScenarioPicker(
                                  value: ref
                                      .read(fakeQuizServiceProvider)
                                      .scenario,
                                  onChanged: (s) => setState(
                                    () =>
                                        ref
                                                .read(fakeQuizServiceProvider)
                                                .scenario =
                                            s,
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                              _body(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: _buttons(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The middle of the screen, by phase.
  Widget _body() {
    switch (_phase) {
      case _Phase.idle:
        return _idleBody();
      case _Phase.signIn:
        return _SignInCard(
          busy: _signingIn,
          onGoogle: _signIn,
          onNotNow: _reset,
        );
      case _Phase.generating:
      case _Phase.success:
        final (srcName, srcCaption) = _sourceLines;
        return Column(
          children: [
            _ProgressCard(
              badge: _badge,
              name: srcName,
              caption: srcCaption,
              done: _phase == _Phase.success,
              questionCount: _result?.questionCount,
            ),
            const SizedBox(height: 20),
            const _TugsyTip(
              'Tip: shorter, focused notes make sharper questions!',
            ),
          ],
        );
      case _Phase.error:
        final f = _failure!;
        final (failedName, _) = _sourceLines;
        final (String alertTitle, AlertKind kind) = switch (f.kind) {
          QuizFailureKind.badNotes => (
            'We couldn\'t use these notes',
            AlertKind.error,
          ),
          QuizFailureKind.quotaUsedUp => (
            'You\'ve used this month\'s free quizzes',
            AlertKind.warning,
          ),
          QuizFailureKind.tooFewQuestions => (
            'Not enough good questions',
            AlertKind.warning,
          ),
          _ => ('Something went wrong', AlertKind.error),
        };
        return Column(
          children: [
            if (f.kind == QuizFailureKind.badNotes) ...[
              _FileCard(
                badge: _badge,
                name: failedName,
                caption: 'Couldn\'t read this',
                error: true,
              ),
              const SizedBox(height: 16),
            ],
            InlineAlert(kind: kind, title: alertTitle, message: f.message),
          ],
        );
    }
  }

  /// Frame 13: paste box, "or", and the upload tile (or the picked file).
  Widget _idleBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Paste your notes', style: AppText.label),
        const SizedBox(height: 8),
        SizedBox(
          height: 170,
          child: TextField(
            controller: _controller,
            expands: true,
            maxLines: null,
            textAlignVertical: TextAlignVertical.top,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            cursorColor: AppColors.brandPrimary,
            style: AppText.body,
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.surface,
              hintText: 'Paste or type your notes here…',
              hintStyle: AppText.body.copyWith(color: AppColors.textDisabled),
              contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            '${_controller.text.length} characters',
            style: AppText.caption,
          ),
        ),
        const SizedBox(height: 18),
        // "—— or ——"
        const Row(
          children: [
            Expanded(
              child: Divider(color: AppColors.borderSubtle, thickness: 2),
            ),
            SizedBox(width: 12),
            Text(
              'or',
              style: TextStyle(
                fontFamily: AppText.fontFamily,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Divider(color: AppColors.borderSubtle, thickness: 2),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (_file == null)
          _UploadTile(busy: _picking, onTap: _picking ? null : _pickFile)
        else
          _FileCard(
            badge: _badge,
            name: _file!.name,
            caption: _formatSize(_file!.size),
            onRemove: () => setState(() => _file = null),
          ),
        if (_fileError != null) ...[
          const SizedBox(height: 12),
          InlineAlert(
            kind: AlertKind.error,
            title: 'Couldn\'t use that file',
            message: _fileError!,
          ),
        ],
      ],
    );
  }

  /// The bottom buttons, by phase.
  Widget _buttons() {
    switch (_phase) {
      case _Phase.idle:
        return PrimaryButton(
          label: 'Generate quiz',
          maxWidth: double.infinity,
          onPressed: _hasInput ? _onGenerate : null,
        );
      case _Phase.signIn:
        return const SizedBox.shrink(); // the card has its own buttons
      case _Phase.generating:
        return SecondaryButton(
          label: 'Close',
          maxWidth: double.infinity,
          onPressed: () => Navigator.pop(context),
        );
      case _Phase.success:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrimaryButton(
              label: 'Review questions',
              maxWidth: double.infinity,
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ReviewScreen(setId: _result!.setId, mode: widget.mode),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SecondaryButton(
              label: 'Done',
              maxWidth: double.infinity,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        );
      case _Phase.error:
        final f = _failure!;
        final (
          String first,
          VoidCallback onFirst,
          String? second,
          VoidCallback? onSecond,
        ) = switch (f.kind) {
          QuizFailureKind.badNotes when _file != null => (
            'Try another file',
            () {
              _reset(clearFile: true);
              _pickFile();
            },
            'Paste text instead',
            () => _reset(clearFile: true),
          ),
          QuizFailureKind.badNotes => ('Edit my notes', _reset, null, null),
          QuizFailureKind.quotaUsedUp => ('OK', _reset, null, null),
          _ => ('Try again', () => _generate(_details!), 'Back', _reset),
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrimaryButton(
              label: first,
              maxWidth: double.infinity,
              onPressed: onFirst,
            ),
            if (second != null) ...[
              const SizedBox(height: 16),
              SecondaryButton(
                label: second,
                maxWidth: double.infinity,
                onPressed: onSecond,
              ),
            ],
          ],
        );
    }
  }
}

// ------------------------------------------------------------------ widgets

/// TEMPORARY debug (only with useFakeQuiz = true): chooses what the fake
/// service does on the next "Generate questions". Delete with the fake.
class _DebugScenarioPicker extends StatelessWidget {
  final FakeScenario value;
  final ValueChanged<FakeScenario> onChanged;

  const _DebugScenarioPicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.warning, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DEBUG · fake result of the next generate',
            style: AppText.caption.copyWith(color: AppColors.warning),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in FakeScenario.values)
                ChoiceChip(
                  label: Text(s.name),
                  selected: s == value,
                  onSelected: (_) => onChanged(s),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The dashed "Upload a file" tile (frame 13).
class _UploadTile extends StatelessWidget {
  final bool busy;
  final VoidCallback? onTap; // null while the picker is open

  const _UploadTile({required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: const _DashedBorderPainter(
        color: AppColors.brandPrimary,
        radius: AppRadius.lg,
        strokeWidth: 2,
      ),
      child: Material(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  height: 48,
                  child: busy
                      ? const Padding(
                          padding: EdgeInsets.all(10),
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: AppColors.brandPrimary,
                          ),
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Image.asset(
                            'assets/images/icon_upload.png',
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const ColoredBox(
                              color: AppColors.canvasAlt,
                              child: Icon(
                                Icons.upload_file_rounded,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Upload a file', style: AppText.subheading),
                      const SizedBox(height: 2),
                      Text(
                        busy
                            ? 'Reading your file… large files can take a few '
                                  'seconds'
                            : 'PDF, Word or text · up to 5 MB · '
                                  '3 free quizzes a month',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A file (or pasted notes): coloured badge, name, caption, optional X.
/// [error] = red outline and red caption (frame 17).
class _FileCard extends StatelessWidget {
  final String badge;
  final String name;
  final String caption;
  final bool error;
  final VoidCallback? onRemove;

  const _FileCard({
    required this.badge,
    required this.name,
    required this.caption,
    this.error = false,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: error ? AppColors.error : AppColors.borderSubtle,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          _Badge(badge),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyStrong,
                ),
                Text(
                  caption,
                  style: AppText.caption.copyWith(
                    color: error ? AppColors.error : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (onRemove != null)
            IconButton(
              onPressed: onRemove,
              tooltip: 'Remove file',
              icon: const Icon(
                Icons.close_rounded,
                color: AppColors.textPrimary,
              ),
            ),
        ],
      ),
    );
  }
}

/// The small pink "PDF" square.
class _Badge extends StatelessWidget {
  final String text;
  const _Badge(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.playerOneSoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        text,
        style: AppText.caption.copyWith(color: AppColors.playerOne),
      ),
    );
  }
}

/// Frame 15's progress card. The server doesn't report its progress, so the
/// bar moves on its own while working and fills when the quiz is ready.
class _ProgressCard extends StatelessWidget {
  final String badge;
  final String name;
  final String caption;
  final bool done;
  final int? questionCount;

  const _ProgressCard({
    required this.badge,
    required this.name,
    required this.caption,
    required this.done,
    this.questionCount,
  });

  @override
  Widget build(BuildContext context) {
    final n = questionCount ?? 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderSubtle, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Badge(badge),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodyStrong,
                    ),
                    Text(caption, style: AppText.caption),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            done
                ? '$n ${n == 1 ? 'question' : 'questions'} ready'
                : 'Writing questions',
            style: AppText.label,
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: done ? 1 : null, // null = keeps moving while we wait
              minHeight: 12,
              backgroundColor: AppColors.canvasAlt,
              color: AppColors.brandPrimary,
            ),
          ),
          const SizedBox(height: 16),
          const _Step(label: 'Uploaded', state: _StepState.done),
          const SizedBox(height: 12),
          _Step(
            label: 'Reading your notes and writing questions',
            state: done ? _StepState.done : _StepState.active,
          ),
          const SizedBox(height: 12),
          _Step(
            label: 'Ready to review',
            state: done ? _StepState.done : _StepState.waiting,
          ),
        ],
      ),
    );
  }
}

enum _StepState { done, active, waiting }

class _Step extends StatelessWidget {
  final String label;
  final _StepState state;
  const _Step({required this.label, required this.state});

  @override
  Widget build(BuildContext context) {
    final dot = switch (state) {
      _StepState.done => Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          color: AppColors.success,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.check_rounded,
          size: 14,
          color: AppColors.textInverse,
        ),
      ),
      _StepState.active => Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          color: AppColors.accent,
          shape: BoxShape.circle,
        ),
      ),
      _StepState.waiting => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.borderSubtle, width: 2),
        ),
      ),
    };
    return Row(
      children: [
        dot,
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: switch (state) {
              _StepState.active => AppText.bodyStrong,
              _StepState.waiting => AppText.bodyMuted,
              _StepState.done => AppText.body,
            },
          ),
        ),
      ],
    );
  }
}

/// Tugsy with a speech bubble.
class _TugsyTip extends StatelessWidget {
  final String text;
  const _TugsyTip(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.playerTwoSoft,
            shape: BoxShape.circle,
          ),
          child: SvgPicture.asset(
            'assets/images/tugsy.svg',
            width: 49.6,
            height: 44.64,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Text(text, style: AppText.body),
          ),
        ),
      ],
    );
  }
}

/// Frame 14: guests sign in before their notes are uploaded.
class _SignInCard extends StatelessWidget {
  final bool busy;
  final VoidCallback onGoogle;
  final VoidCallback onNotNow;

  const _SignInCard({
    required this.busy,
    required this.onGoogle,
    required this.onNotNow,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderStrong, width: 3),
        boxShadow: AppShadows.chunky,
      ),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.playerTwoSoft,
              shape: BoxShape.circle,
            ),
            child: SvgPicture.asset(
              'assets/images/tugsy.svg',
              width: 72,
              height: 64.8,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Sign in to use your notes',
            textAlign: TextAlign.center,
            style: AppText.heading,
          ),
          const SizedBox(height: 8),
          const Text(
            'We save quizzes made from your notes to your account, so you '
            'can replay them anytime.',
            textAlign: TextAlign.center,
            style: AppText.bodyMuted,
          ),
          const SizedBox(height: 16),
          // v3 "Social Button"
          Opacity(
            opacity: busy ? 0.6 : 1,
            child: Container(
              height: 56,
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.borderStrong, width: 2),
                boxShadow: AppShadows.chunky,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: busy ? null : onGoogle,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Image.asset(
                          'assets/images/google_g.png',
                          width: 24,
                          height: 24,
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Text(
                            'Continue with Google',
                            style: AppText.bodyStrong,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Not now',
            maxWidth: double.infinity,
            onPressed: onNotNow,
          ),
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
  static const double _dash = 8;
  static const double _gap = 5;

  const _DashedBorderPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    // Inset by half the stroke so the line stays inside the edge.
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(strokeWidth / 2),
          Radius.circular(radius),
        ),
      );

    // Walk along the outline: draw a dash, skip a gap, repeat.
    for (final metric in outline.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + _dash), paint);
        distance += _dash + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth;
}
