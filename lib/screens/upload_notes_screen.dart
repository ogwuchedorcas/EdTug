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
import '../widgets/screen_frame.dart';

/// Which part of the journey the screen is showing.
enum _Phase { idle, generating, success, error }

/// Where the player pastes notes or picks a file, then watches it generate.
class UploadNotesScreen extends ConsumerStatefulWidget {
  final MatchMode mode;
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

  /// Step 1: ask which subject and what name, then generate.
  Future<void> _onGenerate() async {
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
        _phase = _Phase.error;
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
      _say('You’re already signed in. Tap Generate Quiz to try again.');
      return;
    }
    setState(() => _signingIn = true);
    try {
      final result = await continueWithGoogleFlow(context, ref);
      if (!mounted || result == GoogleAuthResult.cancelled) return;
      // Back to the normal state; the notes or file are still there.
      _reset();
      _say('Signed in! Tap Generate Quiz to continue.');
    } catch (e) {
      debugPrint('Google sign-in failed: $e');
      if (mounted) _say('Could not sign in. Please try again.');
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  /// The bottom button's label and action when something went wrong.
  ({String label, VoidCallback onPressed}) _errorAction(QuizFailure f) {
    switch (f.kind) {
      case QuizFailureKind.notSignedIn:
        return (label: 'Sign in with Google', onPressed: _signIn);

      case QuizFailureKind.badNotes:
        return (
          label: 'Choose another file',
          onPressed: () => _reset(clearFile: true),
        );
      case QuizFailureKind.tooFewQuestions || QuizFailureKind.unknown:
        return (label: 'Try again', onPressed: () => _generate(_details!));
      case QuizFailureKind.quotaUsedUp:
        return (label: 'OK', onPressed: _reset);
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final inputStyle = AppText.input.copyWith(fontSize: 16);

    // The bottom button changes with the phase.
    final String buttonLabel;
    final VoidCallback? onButton;
    switch (_phase) {
      case _Phase.idle:
        buttonLabel = 'Generate Quiz';
        onButton = _hasInput ? _onGenerate : null;
      case _Phase.generating:
        buttonLabel = 'Generate Quiz';
        onButton = null; // dimmed: no second tap while working
      case _Phase.success:
        buttonLabel = 'Done';
        onButton = () => Navigator.pop(context);
      case _Phase.error:
        final action = _errorAction(_failure!);
        buttonLabel = action.label;
        onButton = action.onPressed;
    }

    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.detail,
        horizontalPadding: 35,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 29),
                    GestureDetector(
                      onLongPress: useFakeQuiz
                          ? _cycleScenario
                          : _debugSignInTestUser, // TEMPORARY debug
                      child: Text(
                        'Turn notes into a tug quiz',
                        style: AppText.title.copyWith(color: AppColors.ink),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      'Paste your notes, a chapter, or a PDF and we’ll build '
                      'questions from them',
                      style: AppText.body.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      height: 175,
                      child: TextField(
                        controller: _controller,
                        readOnly: _phase != _Phase.idle,
                        expands: true,
                        maxLines: null,
                        textAlignVertical: TextAlignVertical.top,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        cursorColor: Colors.white,
                        style: inputStyle.copyWith(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: AppColors.slate,
                          hintText: 'Paste or type your notes here…',
                          hintStyle: inputStyle.copyWith(
                            color: AppColors.placeholder,
                          ),
                          contentPadding: const EdgeInsets.fromLTRB(
                            18,
                            17,
                            22,
                            13,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 51),
                    Padding(
                      padding: const EdgeInsets.only(left: 13),
                      child: Text(
                        'Or upload a file',
                        style: AppText.title.copyWith(color: AppColors.ink),
                      ),
                    ),
                    const SizedBox(height: 29),
                    _buildStatusArea(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 40),
              child: PrimaryButton(
                label: buttonLabel,
                maxWidth: 301,
                onPressed: onButton, // null = disabled
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The area where the upload tile sits. It changes with the phase.
  Widget _buildStatusArea() {
    switch (_phase) {
      case _Phase.idle:
        return _buildIdleArea();
      case _Phase.generating:
        return const _GeneratingBlock();
      case _Phase.success:
        return _SuccessBlock(
          name: _details!.name,
          questionCount: _result!.questionCount,
          onReview: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ReviewScreen(setId: _result!.setId, mode: widget.mode,),
            ),
          ),
        );
      case _Phase.error:
        return _ErrorBlock(message: _failure!.message);
    }
  }

  /// The upload tile (or the picked file's row), plus its caption.
  Widget _buildIdleArea() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_file == null)
          Padding(
            padding: const EdgeInsets.only(left: 13),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Material(
                color: AppColors.slate,
                borderRadius: BorderRadius.circular(15),
                child: InkWell(
                  borderRadius: BorderRadius.circular(15),
                  // null while busy = taps are ignored.
                  onTap: _picking ? null : _pickFile,
                  child: SizedBox(
                    width: 87,
                    height: 83,
                    child: Center(
                      child: _picking
                          ? const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: Colors.white,
                              ),
                            )
                          // Placeholder until the Figma icon is exported.
                          : const Icon(
                              Icons.upload_file_rounded,
                              color: Colors.white,
                              size: 40,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          )
        else
          _FileRow(
            name: _file!.name,
            sizeText: _formatSize(_file!.size),
            onRemove: () => setState(() => _file = null),
          ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(left: 13),
          child: Text(
            _fileError ??
                (_picking
                    ? 'Reading your file… large files can take a few seconds'
                    : 'PDF, Word or text · up to 5 MB'),
            style: AppText.body.copyWith(
              fontSize: 13,
              color: _fileError != null ? AppColors.wrong : AppColors.slate,
            ),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ widgets

/// A picked file, shown where the upload tile was. The X removes it.
class _FileRow extends StatelessWidget {
  final String name;
  final String sizeText;
  final VoidCallback onRemove;

  const _FileRow({
    required this.name,
    required this.sizeText,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.slate,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        constraints: const BoxConstraints(minHeight: 77),
        padding: const EdgeInsets.fromLTRB(22, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppText.onDark,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  Text(sizeText, style: AppText.cardCaption),
                ],
              ),
            ),
            IconButton(
              onPressed: onRemove,
              tooltip: 'Remove file',
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

/// "(i) message" line under the status row.
class _InfoLine extends StatelessWidget {
  final String text;
  const _InfoLine(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.ink),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: AppText.body.copyWith(fontSize: 14, color: AppColors.ink),
          ),
        ),
      ],
    );
  }
}

/// "Uploading file" + spinner, with a note about the wait underneath.
class _GeneratingBlock extends StatelessWidget {
  const _GeneratingBlock();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 77,
          padding: const EdgeInsets.only(left: 22, right: 18),
          decoration: BoxDecoration(
            color: AppColors.slate,
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Row(
            children: [
              Expanded(
                child: Center(
                  child: Text('Uploading file', style: AppText.onDark),
                ),
              ),
              SizedBox(
                width: 35,
                height: 35,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        const _InfoLine('Generating Quiz… this can take a minute or two'),
      ],
    );
  }
}

/// The finished set: name, question count, "Ready", and a Review link.
class _SuccessBlock extends StatelessWidget {
  final String name;
  final int questionCount;
  final VoidCallback onReview;

  const _SuccessBlock({
    required this.name,
    required this.questionCount,
    required this.onReview,
  });

  // Figma's green; not in AppColors yet (consider adding `ready`).
  static const _ready = Color(0xFF00DE00);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 77,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            color: AppColors.slate,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: AppText.onDark,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$questionCount ${questionCount == 1 ? 'question' : 'questions'}',
                      style: AppText.cardCaption.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              Text('Ready', style: AppText.onDark.copyWith(color: _ready)),
              const SizedBox(width: 8),
              const Icon(Icons.check_rounded, color: _ready, size: 18),
            ],
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: onReview,
          child: Text(
            'Review Questions',
            style: AppText.body.copyWith(
              fontSize: 14,
              color: AppColors.ink,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    );
  }
}

/// "Error uploading file" row with the reason underneath.
class _ErrorBlock extends StatelessWidget {
  final String message;
  const _ErrorBlock({required this.message});

  // Figma's red; not in AppColors yet (consider adding `error`).
  static const _red = Color(0xFFFF2A2A);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 45, vertical: 28),
          decoration: BoxDecoration(
            color: AppColors.slate,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Text(
            'Error uploading file',
            textAlign: TextAlign.center,
            style: AppText.onDark.copyWith(color: _red),
          ),
        ),
        const SizedBox(height: 11),
        _InfoLine(message),
      ],
    );
  }
}
