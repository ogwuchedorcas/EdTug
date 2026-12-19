import 'dart:async';

import 'package:edtug/core/online/online_match_state.dart';
import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/screens/online_waiting_room.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Frames 33 and 34: type the room code.
class OnlineJoinScreen extends ConsumerStatefulWidget {
  const OnlineJoinScreen({super.key});

  @override
  ConsumerState<OnlineJoinScreen> createState() => _OnlineJoinScreenState();
}

class _OnlineJoinScreenState extends ConsumerState<OnlineJoinScreen> {
  static const _codeLength = 6;

  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _controller.text;
    if (_busy || code.length != _codeLength) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    final me = ref
        .read(profileProvider)
        .when(data: (p) => p, loading: () => null, error: (_, _) => null);

    try {
      await ref
          .read(onlineMatchProvider.notifier)
          .joinRoom(
            code: code,
            name: me?.nickname ?? 'Player',
            avatarId: me?.avatarId ?? 'fox',
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not reach the server. Check your connection.';
      });
      return;
    }
    if (!mounted) return;

    final s = ref.read(onlineMatchProvider);
    if (s.phase == OnlinePhase.failed) {
      setState(() {
        _busy = false;
        _error = s.failure ?? 'Could not join that room.';
      });
      return;
    }
    setState(() => _busy = false);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OnlineWaitingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text;

    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.decor,
        showBackButton: true,
        horizontalPadding: 24,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 40),
                    const Text('Join a room', style: AppText.title),
                    const SizedBox(height: 10),
                    const Text(
                      'Type the 6-character code your friend shared.',
                      style: AppText.body,
                    ),
                    const SizedBox(height: 28),
                    // The boxes are drawn from the text; a see-through text
                    // field on top of them catches the typing and the taps.
                    SizedBox(
                      height: 64,
                      child: Stack(
                        children: [
                          Row(
                            children: [
                              for (var i = 0; i < _codeLength; i++) ...[
                                if (i > 0) const SizedBox(width: 12),
                                Expanded(
                                  child: _CodeBox(
                                    char: i < text.length ? text[i] : '',
                                    active: i == text.length && !_busy,
                                    error: _error != null,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          Positioned.fill(
                            child: TextField(
                              controller: _controller,
                              focusNode: _focus,
                              autofocus: true,
                              autocorrect: false,
                              enableSuggestions: false,
                              showCursor: false,
                              enableInteractiveSelection: false,
                              textCapitalization: TextCapitalization.characters,
                              style: const TextStyle(color: Colors.transparent),
                              cursorColor: Colors.transparent,
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                counterText: '',
                              ),
                              inputFormatters: [
                                // Same letters as the database rule: no I, L, O.
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[2-9a-hjkmnp-zA-HJKMNP-Z]'),
                                ),
                                TextInputFormatter.withFunction(
                                  (old, next) => next.copyWith(
                                    text: next.text.toUpperCase(),
                                  ),
                                ),
                                LengthLimitingTextInputFormatter(_codeLength),
                              ],
                              onChanged: (_) => setState(() => _error = null),
                              onSubmitted: (_) => _join(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 20),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.wrong,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Text(_error!, style: AppText.onDark),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            PrimaryButton(
              label: _busy ? 'Joining...' : 'Join room',
              onPressed: (_busy || text.length != _codeLength) ? null : _join,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _CodeBox extends StatelessWidget {
  final String char;
  final bool active;
  final bool error;

  const _CodeBox({
    required this.char,
    required this.active,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: error
              ? AppColors.wrong
              : (active ? AppColors.orange : AppColors.ink),
          width: active || error ? 3 : 2,
        ),
      ),
      child: Text(
        char,
        style: TextStyle(
          fontFamily: AppText.fontFamily,
          fontSize: 30,
          color: AppColors.ink,
        ),
      ),
    );
  }
}
