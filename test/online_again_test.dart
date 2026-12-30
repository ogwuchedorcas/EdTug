// "Tug again", played by two phones that share one room in memory.
import 'dart:async';

import 'package:edtug/core/models/answer.dart';
import 'package:edtug/core/models/question.dart';
import 'package:edtug/core/online/online_constants.dart';
import 'package:edtug/core/online/online_deck.dart';
import 'package:edtug/core/online/online_match_state.dart';
import 'package:edtug/core/online/online_room.dart';
import 'package:edtug/core/online/room_notes.dart';
import 'package:edtug/core/online/room_parser.dart';
import 'package:edtug/game/tug_stage.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/screens/online_match_screen.dart';
import 'package:edtug/widgets/stage_glow.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sign_in_fakes.dart';

const _code = 'K7P2QX';
const _match = 30000;
const _refused = OnlineFailure(OnlineFailureKind.denied, 'refused');

/// The database: raw data like Firebase's, and the rules that matter here.
class _World {
  int now = 1000000;
  List<Question> questions = const [];
  Map<String, Object?>? room;
  final decks = <String, Map<int, String>>{}; // "round/uid"
  final starts = <String>[];
  final _changes = StreamController<void>.broadcast(sync: true);

  Map<String, Object?> at(String key) =>
      room!.putIfAbsent(key, () => <String, Object?>{}) as Map<String, Object?>;
  Map<String, Object?> round(String rid) =>
      at('rounds').putIfAbsent(rid, () => <String, Object?>{})
          as Map<String, Object?>;
  OnlineRoom? get parsed => parseRoom(_code, room);
  void changed() => _changes.add(null);
}

class _Phone extends Fake implements OnlineRoomService {
  _Phone(this.world, this.uid);
  final _World world;
  final String uid;
  final connection = StreamController<bool>.broadcast();
  bool failNextReady = false;
  int failStarts = 0;
  Completer<void>? slowDeck;

  @override
  int get serverNowMs => world.now;

  @override
  Future<String> createNotesRoom({
    required OnlineSeat host,
    required RoomNotes notes,
    required Duration duration,
  }) async {
    world
      ..questions = notes.questions
      ..room = {
        'meta': {
          'source': 'private',
          'name': notes.name,
          'subject': notes.subjectId,
          'count': notes.questions.length,
          'duration': duration.inMilliseconds,
        },
        'seats': <String, Object?>{'p1': _seat(host)},
      };
    return _code;
  }

  Map<String, Object?> _seat(OnlineSeat s) => {
    'uid': s.uid,
    'name': s.name,
    'avatar': s.avatarId,
  };

  @override
  Future<OnlineRoom> findRoom(String code) async => world.parsed!;
  @override
  Future<List<Question>> loadNotes(OnlineRoom room) async => world.questions;
  @override
  Future<void> joinRoom(String code, OnlineSeat guest) async {
    world.at('seats')['p2'] = _seat(guest);
    world.changed();
  }

  @override
  Future<void> goOnline(String code) async {
    world.at('presence')[uid] = true;
    world.changed();
  }

  @override
  Future<void> markOnline(String code) => goOnline(code);
  @override
  Stream<bool> watchConnection(String code) => connection.stream;
  @override
  Stream<OnlineRoom?> watchRoom(String code) async* {
    yield world.parsed;
    yield* world._changes.stream.map((_) => world.parsed);
  }

  @override
  Future<Map<int, String>> loadDeck(String code, String rid) async =>
      world.decks['$rid/$uid'] ?? const {};

  @override
  Future<void> commitDeck(String code, String rid, OnlineDeck deck) async {
    await slowDeck?.future;
    if (world.decks.containsKey('$rid/$uid')) throw _refused; // write-once
    world.decks['$rid/$uid'] = {
      for (final e in deck.toEntries().entries) int.parse(e.key): e.value,
    };
  }

  @override
  Future<void> markReady(String code, String rid) async {
    if (failNextReady) {
      failNextReady = false;
      throw const OnlineFailure(OnlineFailureKind.network, 'no connection');
    }
    final ready =
        world.round(rid).putIfAbsent('ready', () => <String, Object?>{})
            as Map<String, Object?>;
    if (ready.containsKey(uid) || !world.decks.containsKey('$rid/$uid')) {
      throw _refused;
    }
    ready[uid] = true;
    world.changed();
  }

  @override
  Future<void> startRound(String code, String rid) async {
    if (failStarts-- > 0) throw _refused;
    final ready = world.round(rid)['ready'] as Map? ?? {};
    if (uid != 'alice' || ready.length != 2) throw _refused;
    world.starts.add(rid);
    world.round(rid)['startAt'] = world.now;
    world.room!['currentRound'] = rid;
    world.changed();
  }

  final _picks = <String, Object>{};
  @override
  Future<void> submitAnswer(
    String c,
    String rid,
    int turn,
    Object pick,
  ) async => _picks['$rid/$turn'] = pick;
  @override
  Future<void> claimPoint(String c, String rid, int turn) async {
    final round =
        world.at('points').putIfAbsent(rid, () => <String, Object?>{})
            as Map<String, Object?>;
    (round.putIfAbsent(uid, () => <String, Object?>{}) as Map)['$turn'] = true;
    world.changed();
  }

  @override
  Future<void> leaveRoom(
    String code, {
    required bool isHost,
    required RoomExit exit,
  }) async {
    if (exit != RoomExit.beforeStart) world.at('left')[uid] = true;
    world.at('presence')[uid] = world.now;
    world.changed();
  }
}

MultipleChoiceQuestion _q(int i) => MultipleChoiceQuestion(
  id: 'n_$i',
  subject: 'other',
  topic: 't',
  questionText: 'Question $i?',
  options: const ['a', 'b', 'c', 'd'],
  correctIndex: 1,
);

void main() {
  late _World world;
  late Map<String, _Phone> phones;
  late Map<String, ProviderContainer> apps;

  OnlineMatchNotifier app(String who) =>
      apps[who]!.read(onlineMatchProvider.notifier);
  OnlineMatchState see(String who) => apps[who]!.read(onlineMatchProvider);

  /// Lets the phones notice what happened ([ms] on the server's clock).
  Future<void> pass([int ms = 0]) async {
    world.now += ms;
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  Future<void> finishRound() async {
    await pass(_match + claimGraceMs);
    for (final who in ['alice', 'bob']) {
      expect(see(who).phase, OnlinePhase.finished, reason: who);
    }
  }

  /// Both phones have played a match and look at the result.
  Future<void> playFirstMatch() async {
    world = _World();
    phones = {
      for (final u in ['alice', 'bob']) u: _Phone(world, u),
    };
    apps = {
      for (final u in ['alice', 'bob'])
        u: ProviderContainer(
          retry: (_, _) => null,
          overrides: [
            authServiceProvider.overrideWithValue(FakeAuthService(u)),
            onlineRoomServiceProvider.overrideWithValue(phones[u]!),
          ],
        ),
    };
    for (final a in apps.values) {
      addTearDown(a.dispose);
      a.listen(onlineMatchProvider, (_, _) {});
    }
    await app('alice').hostNotesRoom(
      name: 'Alice',
      avatarId: 'fox',
      notes: RoomNotes(
        name: 'Plants',
        subjectId: 'other',
        questions: [for (var i = 0; i < 6; i++) _q(i)],
      ),
      duration: const Duration(milliseconds: _match),
    );
    await app('bob').joinRoom(code: _code, name: 'Bob', avatarId: 'owl');
    await pass();
    app('bob').readyUp();
    await pass();
    app('alice').hostStart();
    await pass();
    expect(see('bob').phase, OnlinePhase.playing);
    expect(app('bob').answer(const ChoiceAnswer(1)), isTrue);
    await pass();
    await finishRound();
    expect(see('bob').myPoints, 1);
    expect(world.starts, hasLength(1));
  }

  Future<void> bothPlaying(String rid) async {
    for (final who in ['alice', 'bob']) {
      expect(see(who).phase, OnlinePhase.playing, reason: who);
      expect(see(who).room!.currentRoundId, rid);
      expect(see(who).myPoints, 0);
      expect(see(who).question, isNotNull);
      expect(see(who).again.asked, isFalse);
    }
  }

  for (final (first, second) in [('alice', 'bob'), ('bob', 'alice')]) {
    test('$first asks, $second agrees: 3-2-1, then a new match', () async {
      await playFirstMatch();
      app(first).tugAgain();
      await pass();
      expect(see(first).again.asked, isTrue);
      expect(see(first).againMessage, isNull); // the button says it
      expect(see(second).againMessage, contains('wants to tug again!'));
      expect(see(second).again.countdown, isNull);

      app(second).tugAgain();
      await pass();
      for (final who in ['alice', 'bob']) {
        expect(see(who).again.countdown, 3, reason: who);
      }
      await pass(1000);
      expect(see('bob').again.countdown, 2);
      await pass(1000);
      expect(see('bob').again.countdown, 1);
      expect(world.starts, hasLength(1)); // not a moment too early
      await pass(1000);
      await bothPlaying('again2');
      expect(see('bob').remaining.inMilliseconds, _match); // none of it lost
    });
  }

  test('one player alone never starts a match', () async {
    await playFirstMatch();
    app('alice').tugAgain();
    await pass(5000);
    expect(see('alice').againMessage, isNull);
    await pass(againHintAfterMs);
    expect(see('alice').againMessage, contains("Bob hasn't answered yet"));
    await pass(600000);
    expect(world.starts, hasLength(1));
    expect(see('alice').phase, OnlinePhase.finished);
    app('bob').tugAgain(); // still in time
    await pass();
    await pass(againCountdownMs);
    await bothPlaying('again2');
  });

  test('both tap at the same moment: one new match', () async {
    await playFirstMatch();
    app('alice').tugAgain();
    app('bob').tugAgain();
    app('bob').tugAgain(); // a double tap
    await pass();
    await pass(againCountdownMs);
    await bothPlaying('again2');
    expect(world.starts, hasLength(2));
  });

  test('points count in the new match, and a third one follows', () async {
    await playFirstMatch();
    for (final rid in ['again2', 'again3']) {
      app('alice').tugAgain();
      app('bob').tugAgain();
      await pass();
      await pass(againCountdownMs);
      await bothPlaying(rid);
      expect(app('alice').answer(const ChoiceAnswer(1)), isTrue);
      await pass();
      expect(see('bob').opponentPoints, 1);
      await finishRound();
      expect(see('alice').myPoints, 1);
      expect(see('bob').myPoints, 0);
    }
  });

  group('the friend is not there', () {
    test('went home: says so, and asking does nothing', () async {
      await playFirstMatch();
      await app('bob').leave();
      await pass();
      expect(see('alice').friendLeft, isTrue);
      expect(see('alice').againMessage, 'Bob has left.');
      app('alice').tugAgain();
      expect(see('alice').again.asked, isFalse);
    });

    test('asked, then went home: no match can start', () async {
      await playFirstMatch();
      app('bob').tugAgain();
      await pass();
      await app('bob').leave();
      await pass();
      app('alice').tugAgain();
      await pass(10000);
      expect(world.starts, hasLength(1));
      expect(see('alice').againMessage, 'Bob has left.');
    });

    test('goes home during the 3-2-1: it stops', () async {
      await playFirstMatch();
      app('alice').tugAgain();
      app('bob').tugAgain();
      await pass();
      expect(see('alice').again.countdown, 3);
      await app('bob').leave();
      await pass(againCountdownMs);
      expect(see('alice').again.countdown, isNull);
      expect(world.starts, hasLength(1));
    });

    test('lost connection during the 3-2-1: it starts over later', () async {
      await playFirstMatch();
      app('alice').tugAgain();
      app('bob').tugAgain();
      await pass();
      phones['bob']!.connection.add(false); // so his phone knows as well
      await pass();
      world.at('presence')['bob'] = world.now;
      world.changed();
      await pass(againCountdownMs);
      expect(see('alice').againMessage, contains('Bob lost connection'));
      expect(see('bob').againMessage, contains('You are offline'));
      expect(world.starts, hasLength(1));

      phones['bob']!.connection.add(true);
      world.at('presence')['bob'] = true;
      world.changed();
      await pass();
      expect(see('alice').again.countdown, 3);
      await pass(againCountdownMs);
      await bothPlaying('again2');
    });

    test('deleted the room: the result stays, without the button', () async {
      await playFirstMatch();
      app('alice').tugAgain();
      await pass();
      world.room = null;
      world.changed();
      await pass();
      expect(see('alice').phase, OnlinePhase.finished);
      expect(see('alice').againMessage, 'Bob has left.');
      expect(see('alice').again.asked, isFalse);
    });
  });

  group('bad internet', () {
    test('the tap did not get through: try again works', () async {
      await playFirstMatch();
      phones['bob']!.failNextReady = true;
      app('bob').tugAgain();
      await pass();
      expect(see('bob').again.asked, isFalse);
      expect(see('bob').againMessage, contains('Please try again'));
      app('bob').tugAgain(); // the deck was already handed in: it is reused
      app('alice').tugAgain();
      await pass();
      await pass(againCountdownMs);
      await bothPlaying('again2');
    });

    test('the start is refused once: counts down again', () async {
      await playFirstMatch();
      phones['alice']!.failStarts = 1;
      app('alice').tugAgain();
      app('bob').tugAgain();
      await pass();
      await pass(againCountdownMs);
      expect(see('alice').phase, OnlinePhase.finished);
      await pass(againCountdownMs);
      await pass(againCountdownMs);
      await bothPlaying('again2');
    });

    test('went home while the tap was being sent: nothing left over', () async {
      await playFirstMatch();
      final slow = phones['bob']!.slowDeck = Completer<void>();
      app('bob').tugAgain();
      await pass();
      await app('bob').leave();
      slow.complete();
      await pass();
      expect(world.parsed!.againUids, isEmpty);
      expect(see('bob').phase, OnlinePhase.starting);
    });
  });

  testWidgets('the result screen: button, messages, countdown, new match', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The app's own font: the test one is much wider and would overflow.
    final font = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-VariableFont_wght.ttf'));
    await tester.runAsync(font.load);
    // Real waiting, because the phones use real timers.
    await tester.runAsync(playFirstMatch);
    Future<void> settle([int ms = 0]) async {
      await tester.runAsync(() => pass(ms));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: apps['alice']!,
        child: const MaterialApp(home: OnlineMatchScreen()),
      ),
    );
    await settle();
    expect(find.text('Tug again'), findsOneWidget);
    expect(find.text('Back to home'), findsOneWidget);

    final button = tester.getRect(find.text('Tug again'));
    await tester.runAsync(() async => app('bob').tugAgain());
    await settle();
    expect(find.text('Bob wants to tug again!'), findsOneWidget);
    // Right under the scores, and the buttons stay where they were.
    expect(tester.getRect(find.text('Tug again')), button);
    expect(
      tester.getTopLeft(find.text('Bob wants to tug again!')).dy -
          tester.getBottomLeft(find.text('You')).dy,
      inInclusiveRange(0, 24),
    );
    expect(find.text('Get ready to tug again!'), findsNothing);

    await tester.runAsync(() => tester.tap(find.text('Tug again')));
    await settle();
    expect(find.text('Waiting for Bob…'), findsOneWidget);
    expect(find.text('Get ready to tug again!'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await settle(againCountdownMs);
    expect(find.text('Back to home'), findsNothing);
    expect(find.text('Leave'), findsOneWidget); // in the match
    // The background glow sits on the rope.
    final rope = tester.getCenter(find.byType(TugStage));
    expect(
      find.byType(StageGlow),
      paints..circle(x: rope.dx, y: rope.dy, radius: 400 * 1.5 / 2),
    );
    expect(find.textContaining(RegExp(r'^Question \d\?$')), findsOneWidget);

    await settle(_match + claimGraceMs);
    expect(find.text('Tug again'), findsOneWidget);
    await tester.runAsync(() => app('bob').leave());
    await settle();
    expect(find.text('Bob has left.'), findsOneWidget);
    expect(find.text('Tug again'), findsNothing);
    expect(find.text('Back to home'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
