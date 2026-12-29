import 'dart:async';

import 'package:edtug/core/models/question.dart';
import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';
import 'package:edtug/core/online/online_constants.dart';
import 'package:edtug/core/online/online_deck.dart';
import 'package:edtug/core/online/online_match_state.dart';
import 'package:edtug/core/online/online_room.dart';
import 'package:edtug/core/online/room_notes.dart';
import 'package:edtug/core/repositories/question_repo.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/providers/question_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sign_in_fakes.dart';

const _code = 'K7P2QX';
const _alice = OnlineSeat(uid: 'alice', name: 'Alice', avatarId: 'fox');

MultipleChoiceQuestion _q(String id) => MultipleChoiceQuestion(
  id: id,
  subject: 'math',
  topic: 'math_add',
  questionText: '?',
  options: const ['a', 'b', 'c', 'd'],
  correctIndex: 0,
);

class _Questions extends QuestionRepository {
  int version = 1;
  int listVersion = 1; // what the topic list claims
  int? versionAfterRefresh;

  @override
  Future<void> refresh() async => version = versionAfterRefresh ?? version;

  @override
  Future<List<Subject>> getSubjects() async => [
    Subject.fromJson(const {
      'id': 'math',
      'name': 'Math',
      'order': 1,
      'iconKey': 'math',
      'color': '#FFA630',
    }),
  ];

  @override
  Future<List<Topic>> getTopics(String subjectId) async => [
    Topic(
      id: 'math_add',
      subjectId: 'math',
      name: 'Add',
      order: 1,
      questionCount: 2,
      contentVersion: listVersion,
    ),
  ];

  @override
  Future<QuestionPack> getPack(String topicId) async =>
      QuestionPack(version: version, questions: [_q('q1'), _q('q2')]);
}

/// The server, in memory, as seen by one phone ([me]).
class _Server extends Fake implements OnlineRoomService {
  _Server(this.me);
  final String me;

  OnlineSeat? host = _alice, guest;
  Map<String, Object?> presence = {'alice': true};
  String? pending, current;
  int? startAt, endedAt;
  Map<String, int> points = {};
  Set<String> ready = {};
  final decks = <String, Map<int, String>>{};
  bool refuseDecks = false;
  final calls = <String>[];
  String? createdVersion;
  RoomNotes? copied; // the questions in a notes room
  bool notesDamaged = false;

  /// When set, creating / joining waits for it: slow internet.
  Completer<void>? slow;
  final _rooms = StreamController<OnlineRoom?>.broadcast();

  @override
  int serverNowMs = 10000000;

  OnlineRoom? get room => host == null
      ? null
      : OnlineRoom(
          code: _code,
          topicId: 'math_add',
          contentVersion: '1',
          notes: copied == null
              ? null
              : (
                  name: copied!.name,
                  subjectId: copied!.subjectId,
                  count: copied!.questions.length,
                ),
          durationMs: 30000,
          host: host!,
          guest: guest,
          presence: presence,
          pendingRoundId: pending,
          readyUids: ready,
          currentRoundId: current,
          startAtMs: startAt,
          endedAtMs: endedAt,
          points: points,
        );

  Future<void> push() async {
    _rooms.add(room);
    await pumpEventQueue();
  }

  @override
  Future<OnlineRoom> findRoom(String code) async =>
      room ??
      (throw const OnlineFailure(OnlineFailureKind.roomNotFound, 'no room'));

  @override
  Future<String> createRoom({
    required OnlineSeat host,
    required String topicId,
    required String contentVersion,
    required Duration duration,
  }) async {
    await slow?.future;
    calls.add('create');
    createdVersion = contentVersion;
    return _code;
  }

  @override
  Future<String> createNotesRoom({
    required OnlineSeat host,
    required RoomNotes notes,
    required Duration duration,
  }) async {
    await slow?.future;
    calls.add('create notes');
    copied = notes;
    return _code;
  }

  @override
  Future<List<Question>> loadNotes(OnlineRoom room) async => notesDamaged
      ? throw const OnlineFailure(OnlineFailureKind.unknown, 'cannot read')
      : copied!.questions;

  @override
  Future<void> joinRoom(String code, OnlineSeat guest) async {
    await slow?.future;
    calls.add('sit');
    this.guest = guest;
  }

  @override
  Future<void> leaveRoom(
    String code, {
    required bool isHost,
    required RoomExit exit,
  }) async {
    calls.add('leave ${isHost ? 'p1' : 'p2'} ${exit.name}');
  }

  @override
  Future<void> goOnline(String code) async {}
  @override
  Future<void> markOnline(String code) async {}
  @override
  Stream<bool> watchConnection(String code) => const Stream.empty();
  @override
  Stream<OnlineRoom?> watchRoom(String code) => _rooms.stream;

  @override
  Future<Map<int, String>> loadDeck(String code, String roundId) async =>
      decks[me] ?? const {};

  @override
  Future<void> commitDeck(String code, String roundId, OnlineDeck deck) async {
    if (refuseDecks) {
      throw const OnlineFailure(OnlineFailureKind.denied, 'refused');
    }
    calls.add('deck');
    decks[me] = {
      for (final e in deck.toEntries().entries) int.parse(e.key): e.value,
    };
  }

  @override
  Future<void> markReady(String code, String roundId) async {
    calls.add('ready');
    ready = {...ready, me};
  }
}

void main() {
  late _Server server;
  late _Questions questions;
  late ProviderContainer container;

  void phoneOf(String uid) {
    server = _Server(uid);
    questions = _Questions();
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        authServiceProvider.overrideWithValue(FakeAuthService(uid)),
        onlineRoomServiceProvider.overrideWithValue(server),
        questionRepositoryProvider.overrideWithValue(questions),
      ],
    );
    addTearDown(container.dispose);
    container.listen(onlineMatchProvider, (_, _) {});
  }

  OnlineMatchNotifier match() => container.read(onlineMatchProvider.notifier);
  OnlineMatchState now() => container.read(onlineMatchProvider);
  Future<void> join() =>
      match().joinRoom(code: _code, name: 'Bob', avatarId: 'owl');
  Future<void> host() => match().hostRoom(
    name: 'Alice',
    avatarId: 'fox',
    topicId: 'math_add',
    duration: const Duration(seconds: 30),
  );

  group('joining', () {
    setUp(() => phoneOf('bob'));

    test('accepted: same questions, host is there', () async {
      await join();
      expect(server.calls, ['sit']);
      expect(now().phase, OnlinePhase.lobby);
    });

    test('accepted: a newer version came out, so it is fetched', () async {
      questions
        ..version = 0
        ..versionAfterRefresh = 1;
      await join();
      expect(server.calls, ['sit']);
      expect(now().phase, OnlinePhase.lobby);
    });

    test('refused: my questions stay old, and no seat is taken', () async {
      questions.version = 0;
      await join();
      expect(server.calls, isEmpty);
      expect(now().phase, OnlinePhase.failed);
      expect(now().failure, contains('Check your internet'));
    });

    test("refused: the friend's questions are older than mine", () async {
      questions.version = 2;
      await join();
      expect(server.calls, isEmpty);
      expect(now().failure, contains("friend's questions are out of date"));
    });

    test('refused: the host has been gone too long', () async {
      server.presence = {'alice': server.serverNowMs - hostGoneAfterMs - 1};
      await join();
      expect(server.calls, isEmpty);
      expect(now().failure, contains('has left that room'));
    });

    test('accepted: the host is only away for a moment', () async {
      server.presence = {'alice': server.serverNowMs - hostGoneAfterMs};
      await join();
      expect(server.calls, ['sit']);
    });

    test('refused: the room is full', () async {
      server.guest = const OnlineSeat(uid: 'c', name: 'C', avatarId: 'fox');
      await join();
      expect(server.calls, isEmpty);
      expect(now().failure, contains('full'));
    });

    test('refused: the host closed the room', () async {
      server.host = null;
      await join();
      expect(server.calls, isEmpty);
      expect(now().phase, OnlinePhase.failed);
    });
  });

  group('notes rooms', () {
    RoomNotes notes(List<Question> questions) =>
        RoomNotes(name: 'Plants', subjectId: 'other', questions: questions);
    Future<void> hostNotes(RoomNotes notes) => match().hostNotesRoom(
      name: 'Alice',
      avatarId: 'fox',
      notes: notes,
      duration: const Duration(seconds: 30),
    );
    Iterable<String> myDeck() => server.decks[server.me]!.values.toSet();

    test('the host plays the questions that were copied', () async {
      phoneOf('alice');
      await hostNotes(notes([_q('n1'), _q('n2'), _q('not/allowed')]));
      expect(server.calls, ['create notes']);
      expect(server.copied!.questions.map((q) => q.id), ['n1', 'n2']);
      server.guest = const OnlineSeat(uid: 'bob', name: 'Bob', avatarId: 'owl');
      await server.push();
      expect(myDeck(), {'n1', 'n2'});
    });

    test('nothing playable: no room is made', () async {
      phoneOf('alice');
      await hostNotes(notes([_q('not/allowed')]));
      expect(server.calls, isEmpty);
      expect(now().failure, contains("can't be played online"));
    });

    test('host gave up while copying: the room is given back', () async {
      phoneOf('alice');
      final slow = server.slow = Completer<void>();
      final attempt = hostNotes(notes([_q('n1')]));
      await pumpEventQueue();
      await match().leave();
      slow.complete();
      await attempt;
      expect(server.calls, ['create notes', 'leave p1 beforeStart']);
    });

    test('the friend plays them, whatever topics their phone has', () async {
      phoneOf('bob');
      questions.version = 0; // would refuse a built-in room
      server.copied = notes([_q('n1'), _q('n2')]);
      await join();
      expect(server.calls, ['sit']);
      server.pending = 'rnd1';
      await server.push();
      match().readyUp();
      await pumpEventQueue();
      expect(myDeck(), {'n1', 'n2'});
    });

    test('unreadable questions: refused, and no seat is taken', () async {
      phoneOf('bob');
      server
        ..copied = notes([_q('n1')])
        ..notesDamaged = true;
      await join();
      expect(server.calls, isEmpty);
      expect(now().failure, 'cannot read');
    });
  });

  test('refused: joining my own room', () async {
    phoneOf('alice');
    await join();
    expect(server.calls, isEmpty);
    expect(now().failure, contains('your own room'));
  });

  group('the version of a new room', () {
    setUp(() => phoneOf('alice'));

    test('is the newest one when it can be fetched', () async {
      questions.versionAfterRefresh = 2;
      await host();
      expect(server.createdVersion, '2');
    });

    test('is that of the questions, not of the topic list', () async {
      questions.listVersion = 2; // the list is newer than what we have
      await host();
      expect(server.createdVersion, '1');
    });
  });

  group('slow internet', () {
    test('host gave up: the late room is given back', () async {
      phoneOf('alice');
      final slow = server.slow = Completer<void>();
      final attempt = host();
      await pumpEventQueue();
      await match().leave();
      slow.complete();
      await attempt;
      expect(server.calls, ['create', 'leave p1 beforeStart']);
      expect(now().code, isNull);
    });

    test('host waited: the room opens', () async {
      phoneOf('alice');
      final slow = server.slow = Completer<void>();
      final attempt = host();
      await pumpEventQueue();
      slow.complete();
      await attempt;
      expect(server.calls, ['create']);
      expect(now().code, _code);
    });

    test('guest gave up: the late seat is given back', () async {
      phoneOf('bob');
      final slow = server.slow = Completer<void>();
      final attempt = join();
      await pumpEventQueue();
      await match().leave();
      slow.complete();
      await attempt;
      expect(server.calls, ['sit', 'leave p2 beforeStart']);
      expect(now().code, isNull);
    });
  });

  group('leaving', () {
    test('before round 1 the seat is given back', () async {
      phoneOf('bob');
      await join();
      await server.push();
      await match().leave();
      expect(server.calls.last, 'leave p2 beforeStart');
    });

    test('after the start the seat is kept', () async {
      phoneOf('bob');
      await join();
      server.current = 'r1';
      await server.push();
      await match().leave();
      expect(server.calls.last, 'leave p2 duringMatch');
    });

    test('the friend is told when the host closes the room', () async {
      phoneOf('bob');
      await join();
      await server.push();
      expect(now().phase, OnlinePhase.preparing);
      server.host = null;
      await server.push();
      expect(now().phase, OnlinePhase.failed);
      expect(now().failure, 'Your friend closed the room.');
    });
  });

  group('deleting the room', () {
    /// Bob in a running match of 30 s.
    Future<void> play() async {
      phoneOf('bob');
      server
        ..pending = 'r1'
        ..ready = {'alice'};
      await join();
      await server.push();
      match().readyUp();
      await pumpEventQueue();
      server
        ..pending = null
        ..current = 'r1'
        ..startAt = server.serverNowMs
        ..points = {'alice': 1, 'bob': 2};
      await server.push();
      expect(now().phase, OnlinePhase.playing);
    }

    Future<void> clock() => Future.delayed(const Duration(milliseconds: 600));

    test('host leaves before the start: before-start exit', () async {
      phoneOf('alice');
      await host();
      await server.push();
      await match().leave();
      expect(server.calls.last, 'leave p1 beforeStart');
    });

    test('leaving a running match: the room stays', () async {
      await play();
      await match().leave();
      expect(server.calls.last, 'leave p2 duringMatch');
    });

    test('leaving after time is up: the room may go', () async {
      await play();
      server.serverNowMs += 30000 + claimGraceMs;
      await clock();
      expect(now().phase, OnlinePhase.finished);
      await match().leave();
      expect(server.calls.last, 'leave p2 afterMatch');
    });

    test('leaving after the whistle: the room may go', () async {
      await play();
      server.endedAt = server.serverNowMs;
      await server.push();
      await clock();
      await match().leave();
      expect(server.calls.last, 'leave p2 afterMatch');
    });

    test('the result stays on screen when the friend deletes the room', () async {
      await play();
      server.serverNowMs += 30000 + claimGraceMs;
      await clock();
      server.host = null;
      await server.push();
      expect(now().phase, OnlinePhase.finished);
      expect(now().myPoints, 2);
      expect(now().opponentPoints, 1);
    });

    test('back online after the end, room gone: still a result', () async {
      await play();
      server.serverNowMs += 30000 + claimGraceMs;
      server.host = null;
      await server.push();
      expect(now().phase, OnlinePhase.finished);
    });

    test('back online after a whistle, room gone: a clear message', () async {
      await play();
      server.host = null;
      await server.push();
      expect(now().phase, OnlinePhase.failed);
      expect(now().failure, 'The match is over and your friend has left.');
    });
  });

  group('getting ready', () {
    setUp(() async {
      phoneOf('bob');
      server
        ..pending = 'r1'
        ..ready = {'alice'};
    });

    test('a new guest hands in a deck after tapping ready', () async {
      await join();
      await server.push();
      expect(server.calls, ['sit']); // not before the tap
      match().readyUp();
      await pumpEventQueue();
      expect(server.calls, ['sit', 'deck', 'ready']);
    });

    test('a guest who comes back plays with the same deck', () async {
      server
        ..decks['bob'] = {1: 'q2', 2: 'q1'}
        ..ready = {'alice', 'bob'};
      await join();
      await server.push();
      expect(server.calls, ['sit']); // nothing handed in twice
      expect(now().phase, OnlinePhase.preparing);
    });

    test('no answer keys on the server: a clear message', () async {
      server.refuseDecks = true;
      await join();
      await server.push();
      match().readyUp();
      await pumpEventQueue();
      expect(now().phase, OnlinePhase.failed);
      expect(now().failure, contains("can't be played online yet"));
    });
  });

  group('rebuilding a deck', () {
    final pool = [_q('q1'), _q('q2')];
    test('accepted: every question is on this phone', () {
      final deck = OnlineDeck.fromEntries(pool, {1: 'q2', 2: 'q1'})!;
      expect(deck.forTurn(1).id, 'q2');
      expect(deck.forTurn(2).id, 'q1');
    });
    test('refused: a question is missing here', () {
      expect(OnlineDeck.fromEntries(pool, {1: 'q2', 2: 'gone'}), isNull);
    });
  });
}
