import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/models/quiz_failure.dart';
import '../core/models/quiz_set.dart';

/// Gives the player's sign-in pass, or null when nobody is signed in.
/// `refresh: true` asks Firebase for a brand new one.
typedef GetPass = Future<String?> Function({bool refresh});

const _signInFailure = QuizFailure(
  QuizFailureKind.notSignedIn,
  'Please sign in with Google to make quizzes from your notes.',
);
const _unknownFailure = QuizFailure(
  QuizFailureKind.unknown,
  'Something went wrong. Please try again.',
);

/// Talks to the quiz server (functions/lib/http_handler.js describes the
/// request and the replies). It doesn't know which company hosts the server:
/// moving it only changes [address].
class QuizServerClient {
  /// Null until the server is live: then nothing is ever sent.
  final Uri? address;
  final GetPass getPass;
  final http.Client Function() _newClient;

  /// A little longer than the server's own cut-off (150 s in vercel.json).
  final Duration timeout;

  QuizServerClient({
    required this.address,
    required this.getPass,
    http.Client Function()? newClient,
    this.timeout = const Duration(seconds: 160),
  }) : _newClient = newClient ?? http.Client.new;

  Future<GenerateResult> generate({
    required Uint8List fileBytes,
    required String subject,
    required String setName,
  }) async {
    final address = this.address;
    if (address == null) {
      throw const QuizFailure(
        QuizFailureKind.unavailable,
        'Making quizzes from notes is not ready yet. Please check back soon.',
      );
    }
    final client = _newClient();
    try {
      Future<http.Response> send(String pass) => client
          .post(
            address,
            headers: {
              'Content-Type': 'application/octet-stream',
              'Authorization': 'Bearer $pass',
              // Headers only carry plain letters, so names are encoded.
              'X-Quiz-Subject': Uri.encodeComponent(subject),
              'X-Quiz-Name': Uri.encodeComponent(setName),
            },
            body: fileBytes,
          )
          .timeout(timeout);

      var response = await send(await _pass());
      // A refused pass may simply be old, for example just after a guest
      // signed in with Google. Nothing was used up, so try once with a new one.
      if (response.statusCode == 401 || response.statusCode == 403) {
        response = await send(await _pass(refresh: true));
      }
      return _read(response);
    } on QuizFailure {
      rethrow;
    } on TimeoutException {
      throw const QuizFailure(
        QuizFailureKind.unknown,
        'This is taking longer than usual. Check My Notes in a minute, '
        'before you try again.',
      );
    } on SocketException catch (e) {
      throw _offline(e);
    } on http.ClientException catch (e) {
      throw _offline(e);
    } catch (e) {
      debugPrint('Quiz server failed: ${e.runtimeType}');
      throw _unknownFailure;
    } finally {
      client.close();
    }
  }

  Future<String> _pass({bool refresh = false}) async =>
      await getPass(refresh: refresh) ?? (throw _signInFailure);

  QuizFailure _offline(Object e) {
    debugPrint('Quiz server not reached: ${e.runtimeType}');
    // The connection can also drop after the quiz was made, hence My Notes.
    return const QuizFailure(
      QuizFailureKind.offline,
      'Check your internet connection. If it dropped while you were waiting, '
      'look in My Notes first: your quiz may already be there.',
    );
  }

  GenerateResult _read(http.Response response) {
    // Not our server's JSON (a host's own error page, for example)?
    Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      body = null;
    }
    if (body
        case {
          'setId': final String setId,
          'questionCount': final int questionCount,
          'dropped': final int dropped,
        }
        when response.statusCode == 200) {
      return GenerateResult(
        setId: setId,
        questionCount: questionCount,
        dropped: dropped,
      );
    }
    if (body case {
      'error': {'code': final String code, 'message': final String message},
    }) {
      debugPrint('Quiz server said no: $code');
      throw switch (code) {
        'unauthenticated' || 'google-required' => _signInFailure,
        'bad-notes' => QuizFailure(QuizFailureKind.badNotes, message),
        'quota-used-up' => QuizFailure(QuizFailureKind.quotaUsedUp, message),
        'too-few-questions' => QuizFailure(
          QuizFailureKind.tooFewQuestions,
          message,
        ),
        'unavailable' => QuizFailure(QuizFailureKind.unavailable, message),
        _ => QuizFailure(QuizFailureKind.unknown, message),
      };
    }
    debugPrint('Quiz server gave an odd reply: ${response.statusCode}');
    throw _unknownFailure;
  }
}
