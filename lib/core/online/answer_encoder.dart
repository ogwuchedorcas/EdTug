import '../models/question.dart';

final _plain = RegExp(r'^[a-z0-9 _-]$');

/// Turns typed text into the text stored in the database key.
/// Returns null when it can never match a key: empty, too long, or not English
/// letters/digits/symbols. Must give exactly the same result as keys.js.
String? encodeTypedAnswer(String raw) {
  final clean = TypedQuestion.normalize(raw);
  if (clean.isEmpty) return null;
  final out = StringBuffer();
  for (final rune in clean.runes) {
    final ch = String.fromCharCode(rune);
    if (_plain.hasMatch(ch)) {
      out.write(ch);
    } else if (rune > 127) {
      return null;
    } else {
      out.write('%${rune.toRadixString(16).toUpperCase().padLeft(2, '0')}');
    }
  }
  final text = out.toString();
  return text.length > 60 ? null : text;
}