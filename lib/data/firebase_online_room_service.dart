import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseException;
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../core/models/question.dart';
import '../core/online/online_deck.dart';
import '../core/online/online_ids.dart';
import '../core/online/online_room.dart';
import '../core/online/room_notes.dart';
import '../core/online/room_parser.dart';

/// A game write the server has not answered after this long means "we are
/// disconnected", even if the library's own flag still says connected.
/// Placeholder: tune with real phones.
const _stallAfter = Duration(seconds: 5);

class FirebaseOnlineRoomService implements OnlineRoomService {
  FirebaseOnlineRoomService(this._db, this._uid) {
    _offsetSub = _db.ref('.info/serverTimeOffset').onValue.listen((e) {
      final v = e.snapshot.value;
      if (v is num) _offsetMs = v.toInt();
    });
  }

  final FirebaseDatabase _db;
  final String Function() _uid; // read at call time, never stored
  int _offsetMs = 0;
  StreamSubscription<DatabaseEvent>? _offsetSub;
  StreamSubscription<DatabaseEvent>? _connSub;

  // The connection verdict, shared by the flag, the probe and the game writes.
  StreamController<bool>? _connOut;
  bool? _lastConn;

  void dispose() {
    _offsetSub?.cancel();
    _connSub?.cancel();
  }

  @override
  int get serverNowMs => DateTime.now().millisecondsSinceEpoch + _offsetMs;

  void _emitConn(bool value) {
    final out = _connOut;
    if (out == null || out.isClosed || _lastConn == value) return;
    _lastConn = value;
    out.add(value);
  }

  // The error codes below are from memory of the plugin; verify when we see
  // real failures.
  OnlineFailure _failure(FirebaseException e) => switch (e.code) {
    'permission-denied' => const OnlineFailure(
      OnlineFailureKind.denied,
      'Something went wrong with this room. Please make a new one.',
    ),
    'network-error' || 'disconnected' || 'unavailable' => const OnlineFailure(
      OnlineFailureKind.network,
      'No connection. Check your internet and try again.',
    ),
    _ => const OnlineFailure(
      OnlineFailureKind.unknown,
      'Something went wrong. Please try again.',
    ),
  };

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (e) {
      debugPrint('online: database error ${e.code}');
      throw _failure(e);
    }
  }

  /// A game write that doubles as a connection alarm: unanswered for
  /// [_stallAfter] means disconnected; any answer from the server (even a
  /// refusal) means connected.
  Future<T> _watched<T>(Future<T> Function() action) async {
    final stall = Timer(_stallAfter, () => _emitConn(false));
    try {
      final result = await _guard(action);
      _emitConn(true);
      return result;
    } on OnlineFailure catch (e) {
      if (e.kind == OnlineFailureKind.denied) _emitConn(true);
      rethrow;
    } finally {
      stall.cancel();
    }
  }

  @override
  Stream<bool> watchConnection(String code) {
    StreamSubscription<DatabaseEvent>? flagSub;
    Timer? deadline;
    var probing = false;

    // One write that only completes when the server answers.
    Future<void> probe() async {
      if (probing) return;
      probing = true;
      deadline?.cancel();
      deadline = Timer(const Duration(seconds: 6), () => _emitConn(false));
      try {
        await _db.ref('rooms/$code/presence/${_uid()}').set(true);
        deadline?.cancel();
        _emitConn(true);
      } catch (_) {
        deadline?.cancel();
        _emitConn(false);
      } finally {
        probing = false;
      }
    }

    late final StreamController<bool> out;
    out = StreamController<bool>(
      onListen: () {
        _connOut = out;
        _lastConn = null;
        flagSub = _db.ref('.info/connected').onValue.listen((e) {
          if (e.snapshot.value == true) {
            deadline?.cancel();
            _emitConn(true);
          } else {
            probe();
          }
        });
      },
      onCancel: () {
        flagSub?.cancel();
        deadline?.cancel();
        if (identical(_connOut, out)) _connOut = null;
      },
    );
    return out.stream;
  }

  @override
  Future<void> markOnline(String code) =>
      _guard(() => _db.ref('rooms/$code/presence/${_uid()}').set(true));

  Map<String, Object?> _seatMap(OnlineSeat s) => {
    'uid': s.uid,
    'name': s.name,
    'avatar': s.avatarId,
  };

  @override
  Future<String> createRoom({
    required OnlineSeat host,
    required String topicId,
    required String contentVersion,
    required Duration duration,
  }) => _openRoom(
    host: host,
    duration: duration,
    about: (_) => {
      'source': 'builtin',
      'topic': topicId,
      'version': contentVersion,
      'keySet': 'builtin_${topicId}_$contentVersion',
    },
  );

  @override
  Future<String> createNotesRoom({
    required OnlineSeat host,
    required RoomNotes notes,
    required Duration duration,
  }) async {
    final code = await _openRoom(
      host: host,
      duration: duration,
      about: (code) => {
        'source': 'private',
        'keySet': code, // the room has its own answer sheet
        'name': notes.name,
        'subject': notes.subjectId,
        'count': notes.questions.length,
      },
    );
    try {
      // One write: a friend sees all the questions or none.
      await _guard(
        () => _db.ref().update({
          for (final q in notes.questions) ...{
            'rooms/$code/questions/${q.id}': RoomNotes.questionToRoom(q),
            'keys/$code/${q.id}': RoomNotes.answerSheetFor(q),
          },
        }),
      );
    } catch (_) {
      // Nobody has the code yet, so the half-made room can go.
      try {
        await _deleteRoom(code);
      } catch (e) {
        debugPrint('online: could not remove half-made room $code: $e');
      }
      rethrow;
    }
    return code;
  }

  @override
  Future<List<Question>> loadNotes(OnlineRoom room) async {
    final info = room.notes!;
    final snap = await _guard(
      () => _db.ref('rooms/${room.code}/questions').get(),
    );
    return RoomNotes.questionsFromRoom(
          snap.value,
          count: info.count,
          subjectId: info.subjectId,
          code: room.code,
        ) ??
        (throw const OnlineFailure(
          OnlineFailureKind.unknown,
          'We could not read the questions in that room. Ask your friend to '
          'make a new one.',
        ));
  }

  /// Finds a free code, writes what the room is [about], and takes seat 1.
  Future<String> _openRoom({
    required OnlineSeat host,
    required Duration duration,
    required Map<String, Object?> Function(String code) about,
  }) async {
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = newRoomCode();
      try {
        await _db.ref('rooms/$code/meta').set({
          ...about(code),
          'duration': duration.inMilliseconds,
          'host': host.uid,
          'createdAt': ServerValue.timestamp,
        });
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') continue; // code already taken
        throw _failure(e);
      }
      await _guard(() => _db.ref('rooms/$code/seats/p1').set(_seatMap(host)));
      return code;
    }
    throw const OnlineFailure(
      OnlineFailureKind.unknown,
      'Could not find a free room code.',
    );
  }

  static const _notFound = OnlineFailure(
    OnlineFailureKind.roomNotFound,
    'We could not find that room. Check the code and try again.',
  );

  @override
  Future<OnlineRoom> findRoom(String code) async {
    if (!RegExp(r'^[2-9A-HJKMNP-Z]{6}$').hasMatch(code)) throw _notFound;
    final snap = await _guard(() => _db.ref('rooms/$code').get());
    // Null too when the host closed the room.
    return parseRoom(code, snap.value) ?? (throw _notFound);
  }

  @override
  Future<void> joinRoom(String code, OnlineSeat guest) async {
    try {
      await _guard(() => _db.ref('rooms/$code/seats/p2').set(_seatMap(guest)));
    } on OnlineFailure catch (e) {
      if (e.kind != OnlineFailureKind.denied) rethrow;
      // Something changed between looking and sitting down.
      throw const OnlineFailure(
        OnlineFailureKind.roomFull,
        'That room was just taken or closed. Ask your friend for a new code.',
      );
    }
  }

  @override
  Stream<OnlineRoom?> watchRoom(String code) => _db
      .ref('rooms/$code')
      .onValue
      .map((e) => parseRoom(code, e.snapshot.value));

  @override
  Future<void> goOnline(String code) async {
    await _connSub?.cancel();
    final ref = _db.ref('rooms/$code/presence/${_uid()}');
    // Runs at the first connection AND after every reconnect.
    _connSub = _db.ref('.info/connected').onValue.listen((e) async {
      if (e.snapshot.value != true) return;
      try {
        await ref.onDisconnect().set(ServerValue.timestamp);
        await ref.set(true);
      } catch (err) {
        debugPrint('presence setup failed (retried on reconnect): $err');
      }
    });
  }

  @override
  Future<void> leaveRoom(
    String code, {
    required bool isHost,
    required RoomExit exit,
  }) async {
    await _connSub?.cancel();
    _connSub = null;
    final ref = _db.ref('rooms/$code/presence/${_uid()}');
    if (exit != RoomExit.beforeStart) {
      // Tells the friend this is not just a lost connection. Only a nicety, so
      // it is not waited for and may fail.
      unawaited(
        _db
            .ref('rooms/$code/left/${_uid()}')
            .set(true)
            .catchError((Object e) => debugPrint('online: left note $e')),
      );
    }
    await _guard(() async {
      await ref.onDisconnect().cancel();
      await ref.set(ServerValue.timestamp);
      // Clean up last: only a seated player may write their presence, and if
      // both leave together, whoever comes second sees that the other is gone.
      switch (exit) {
        case RoomExit.beforeStart when isHost:
          await _deleteRoom(code);
        case RoomExit.beforeStart:
          await _db.ref('rooms/$code/seats/p2').remove();
        case RoomExit.duringMatch:
          break;
        case RoomExit.afterMatch:
          try {
            await _deleteRoom(code);
          } on FirebaseException catch (e) {
            // Refused while the friend is still there: they delete it later.
            if (e.code != 'permission-denied') rethrow;
            debugPrint('online: room $code kept, friend still there');
          }
      }
    });
  }

  /// All or nothing: the rules allow the decks, answers and a notes room's
  /// answer sheet to go only together with their room.
  Future<void> _deleteRoom(String code) async {
    final source = await _db.ref('rooms/$code/meta/source').get();
    await _db.ref().update({
      'rooms/$code': null,
      'decks/$code': null,
      'answers/$code': null,
      if (source.value == 'private') 'keys/$code': null,
    });
    debugPrint('online: room $code deleted');
  }

  @override
  Future<Map<int, String>> loadDeck(String code, String roundId) async {
    final snap = await _guard(
      () => _db.ref('decks/$code/$roundId/${_uid()}').get(),
    );
    // Keys 1, 2, 3... can come back as a List (slot 0 empty).
    final raw = snap.value;
    final map = raw is List ? raw.asMap() : raw;
    if (map is! Map) return const {};
    return {
      for (final e in map.entries)
        if (e.value is String) int.parse('${e.key}'): e.value as String,
    };
  }

  @override
  Future<void> commitDeck(String code, String roundId, OnlineDeck deck) =>
      _guard(
        () => _db.ref('decks/$code/$roundId/${_uid()}').update(deck.toEntries()),
      );

  @override
  Future<void> markReady(String code, String roundId) => _guard(
    () => _db.ref('rooms/$code/rounds/$roundId/ready/${_uid()}').set(true),
  );

  @override
  Future<void> startRound(String code, String roundId) => _guard(
    () => _db.ref('rooms/$code').update({
      'rounds/$roundId/startAt': ServerValue.timestamp,
      'currentRound': roundId,
    }),
  );

  @override
  Future<void> submitAnswer(
    String code,
    String roundId,
    int turn,
    Object pick,
  ) => _watched(
    () => _db.ref('answers/$code/$roundId/${_uid()}').update({
      'lastAt': ServerValue.timestamp,
      'picks/$turn': pick,
    }),
  );

  @override
  Future<void> claimPoint(String code, String roundId, int turn) => _watched(
    () => _db.ref('rooms/$code/points/$roundId/${_uid()}/$turn').set(true),
  );

  @override
  Future<void> endRoundEarly(String code, String roundId) => _guard(
    () => _db.ref('rooms/$code/rounds/$roundId/endedAt').set(ServerValue.timestamp),
  );
}