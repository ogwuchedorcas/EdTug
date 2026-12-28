import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:edtug/core/models/quiz_failure.dart';
import 'package:edtug/core/models/quiz_set.dart';
import 'package:edtug/data/quiz_server_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final requests = <http.Request>[];
  final passes = <bool>[]; // one entry per pass asked for: was it a new one?

  setUp(() {
    requests.clear();
    passes.clear();
  });

  http.Response json(int status, Object body) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);
  http.Response refusal(int status, String code, [String message = 'why']) =>
      json(status, {
        'error': {'code': code, 'message': message},
      });
  final good = json(200, {'setId': 's1', 'questionCount': 6, 'dropped': 2});

  Future<GenerateResult> send(
    FutureOr<http.Response> Function(int attempt) reply, {
    String name = 'Plants',
    bool signedIn = true,
    bool live = true,
    Duration timeout = const Duration(seconds: 5),
  }) =>
      QuizServerClient(
        address: live ? Uri.parse('https://quiz.test/api/generate-quiz') : null,
        timeout: timeout,
        getPass: ({bool refresh = false}) async {
          passes.add(refresh);
          if (!signedIn) return null;
          return refresh ? 'new-pass' : 'old-pass';
        },
        newClient: () => MockClient((request) async {
          requests.add(request);
          return reply(requests.length);
        }),
      ).generate(
        fileBytes: Uint8List.fromList([1, 2, 255]),
        subject: 'science',
        setName: name,
      );

  Matcher fails(QuizFailureKind kind, [Object? message]) => throwsA(
    isA<QuizFailure>()
        .having((f) => f.kind, 'kind', kind)
        .having((f) => f.message, 'message', message ?? isNotEmpty),
  );

  test('sends the raw file, the pass and an encoded name', () async {
    final result = await send((_) => good, name: 'Été & plants 🌱');
    expect((result.setId, result.questionCount, result.dropped), ('s1', 6, 2));

    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.bodyBytes, [1, 2, 255]);
    expect(request.headers['authorization'], 'Bearer old-pass');
    expect(request.headers['content-type'], 'application/octet-stream');
    expect(
      Uri.decodeComponent(request.headers['x-quiz-name']!),
      'Été & plants 🌱',
    );
    expect(request.url.query, isEmpty);
  });

  test('sends nothing while the server is not live', () async {
    await expectLater(
      send((_) => good, live: false),
      fails(QuizFailureKind.unavailable),
    );
    expect(requests, isEmpty);
  });

  test('sends nothing when nobody is signed in', () async {
    await expectLater(
      send((_) => good, signedIn: false),
      fails(QuizFailureKind.notSignedIn),
    );
    expect(requests, isEmpty);
  });

  test('a refused pass is renewed once, then works', () async {
    final result = await send(
      (attempt) => attempt == 1 ? refusal(403, 'google-required') : good,
    );
    expect(result.setId, 's1');
    expect(passes, [false, true]);
    expect(requests.last.headers['authorization'], 'Bearer new-pass');
  });

  test('a real guest is refused after one renewal, not forever', () async {
    await expectLater(
      send((_) => refusal(403, 'google-required')),
      fails(QuizFailureKind.notSignedIn),
    );
    expect(requests, hasLength(2));
  });

  for (final (status, code, kind) in [
    (400, 'bad-notes', QuizFailureKind.badNotes),
    (429, 'quota-used-up', QuizFailureKind.quotaUsedUp),
    (422, 'too-few-questions', QuizFailureKind.tooFewQuestions),
    (503, 'unavailable', QuizFailureKind.unavailable),
    (504, 'timed-out', QuizFailureKind.unknown),
    (500, 'internal', QuizFailureKind.unknown),
  ]) {
    test('"$code" keeps the server\'s message and is not resent', () async {
      await expectLater(
        send((_) => refusal(status, code, 'Too short – try again')),
        fails(kind, 'Too short – try again'),
      );
      expect(requests, hasLength(1));
    });
  }

  test('no connection says so', () async {
    await expectLater(
      send((_) => throw const SocketException('down')),
      fails(QuizFailureKind.offline),
    );
    await expectLater(
      send((_) => throw http.ClientException('dropped')),
      fails(QuizFailureKind.offline),
    );
  });

  test('a very slow server ends the wait', () async {
    await expectLater(
      send(
        (_) => Completer<http.Response>().future,
        timeout: const Duration(milliseconds: 50),
      ),
      fails(QuizFailureKind.unknown, contains('My Notes')),
    );
  });

  test("a host's own error page or a broken reply is handled", () async {
    for (final reply in [
      http.Response('<html>502</html>', 502),
      http.Response('', 200),
      json(200, {'setId': 5}),
      json(413, 'too big'),
    ]) {
      await expectLater(send((_) => reply), fails(QuizFailureKind.unknown));
    }
  });
}
