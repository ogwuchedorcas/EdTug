import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseException;
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../core/online/online_deck.dart';
import '../core/online/online_ids.dart';
import '../core/online/online_room.dart';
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
      'The database refused this.',
    ),
    'network-error' || 'disconnected' || 'unavailable' => const OnlineFailure(
      OnlineFailureKind.network,
      'No connection.',
    ),
    _ => OnlineFailure(OnlineFailureKind.unknown, 'Database error: ${e.code}'),
  };

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (e) {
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
  }) async {
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = newRoomCode();
      try {
        await _db.ref('rooms/$code/meta').set({
          'source': 'builtin',
          'topic': topicId,
          'version': contentVersion,
          'keySet': 'builtin_${topicId}_$contentVersion',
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

  @override
  Future<void> joinRoom(String code, OnlineSeat guest) async {
    final clean = code.trim().toUpperCase();
    if (!RegExp(r'^[2-9A-HJKMNP-Z]{6}$').hasMatch(clean)) {
      throw const OnlineFailure(OnlineFailureKind.roomNotFound, 'No such room.');
    }
    final snap = await _guard(() => _db.ref('rooms/$clean').get());
    final root = asStringMap(snap.value);
    final meta = asStringMap(root?['meta']);
    if (root == null || meta == null) {
      throw const OnlineFailure(OnlineFailureKind.roomNotFound, 'No such room.');
    }
    if (meta['source'] != 'builtin') {
      throw const OnlineFailure(
        OnlineFailureKind.unknown,
        'This kind of room is not supported yet.',
      );
    }
    if (asStringMap(root['seats'])?['p2'] != null) {
      throw const OnlineFailure(OnlineFailureKind.roomFull, 'The room is full.');
    }
    await _guard(() => _db.ref('rooms/$clean/seats/p2').set(_seatMap(guest)));
  }

  @override
  Stream<OnlineRoom> watchRoom(String code) => _db
      .ref('rooms/$code')
      .onValue
      .map((e) => parseRoom(code, e.snapshot.value))
      .where((r) => r != null)
      .map((r) => r!);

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
  Future<void> leaveRoom(String code) async {
    await _connSub?.cancel();
    _connSub = null;
    final ref = _db.ref('rooms/$code/presence/${_uid()}');
    await _guard(() async {
      await ref.onDisconnect().cancel();
      await ref.set(ServerValue.timestamp);
    });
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