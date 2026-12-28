import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/content_provider.dart';
import 'inline_alert.dart';
import 'secondary_button.dart';

/// Shown instead of a list of subjects or topics that couldn't be loaded.
class LoadError extends ConsumerStatefulWidget {
  final String what; // "subjects" or "topics"
  const LoadError({super.key, required this.what});

  @override
  ConsumerState<LoadError> createState() => _LoadErrorState();
}

class _LoadErrorState extends ConsumerState<LoadError> {
  bool _busy = false;

  Future<void> _retry() async {
    setState(() => _busy = true);
    await ref.read(reloadContentProvider)();
    // If it worked, the list has already replaced this message.
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InlineAlert(
          kind: AlertKind.error,
          title: 'We couldn\'t load the ${widget.what}',
          message: 'Check your internet and try again.',
        ),
        const SizedBox(height: 16),
        Center(
          child: SecondaryButton(
            label: _busy ? 'Trying again...' : 'Retry',
            onPressed: _busy ? null : _retry,
          ),
        ),
      ],
    );
  }
}
