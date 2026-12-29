import 'dart:async';

import 'package:edtug/core/models/answer.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/question.dart';
import '../core/online/answer_encoder.dart';
import '../core/online/online_constants.dart';
import '../core/online/online_deck.dart';
import '../core/online/online_ids.dart';
import '../core/online/online_match_state.dart';
import '../core/online/online_room.dart';
import '../core/online/online_round_view.dart';
import '../core/online/room_notes.dart';
import '../core/repositories/question_repo.dart';
import '../data/firebase_online_room_service.dart';
import '../data/realtime_database.dart';
import 'auth_providers.dart';
import 'question_providers.dart';

final onlineRoomServiceProvider = Provider<OnlineRoomService>((ref) {
  final service = FirebaseOnlineRoomService(
    realtimeDatabase,
    () => FirebaseAuth.instance.currentUser!.uid,
  );
  ref.onDispose(service.dispose);
  return service;
});

class OnlineMatchNotifier extends Notifier<OnlineMatchState> {
  static const _initial = OnlineMatchState(phase: OnlinePhase.starting);

  OnlineRoomService get _service => ref.read(onlineRoomServiceProvider);

  StreamSubscription<OnlineRoom?>? _roomSub;
  StreamSubscription<bool>? _connSub;
  Timer? _ticker;
  List<Question> _pool = const [];
  OnlineDeck? _deck;
  String? _myRoundId;
  int _session = 0; // goes up when a room attempt is replaced or given up
  bool _isHost = false;
  bool _creating = false;
  bool _startSent = false;
  bool _readyRequested = false; // the guest tapped "I'm ready"
  bool _startRequested = false; // the host tapped "Start"
  bool _whistleBusy = false;
  bool _healing = false; // repairing a false lost-time in my presence

  // "Tug again": the next round, prepared while the result is on screen.
  String? _againRid;
  OnlineDeck? _againDeck;
  int? _againStartsAtMs; // when the 3-2-1 runs out
  bool _againStartSent = false;

  int _turn = 1;
  int _lastTapMs = 0;
  int _lastTickMs = 0;
  Future<void> _writes = Future.value();

  @override
  OnlineMatchState build() {
    ref.onDispose(_cancelAll);
    return _initial;
  }

  void _cancelAll() {
    _roomSub?.cancel();
    _connSub?.cancel();
    _ticker?.cancel();
    _roomSub = null;
    _connSub = null;
    _ticker = null;
  }

  void _reset() {
    _session++;
    _cancelAll();
    _pool = const [];
    _deck = null;
    _myRoundId = null;
    _isHost = false;
    _creating = false;
    _startSent = false;
    _readyRequested = false;
    _startRequested = false;
    _whistleBusy = false;
    _healing = false;
    _clearAgain();
    _turn = 1;
    _lastTapMs = 0;
    _lastTickMs = 0;
    _writes = Future.value();
  }

  void _clearAgain() {
    _againRid = null;
    _againDeck = null;
    _againStartsAtMs = null;
    _againStartSent = false;
  }

  void _startTicker() {
    _ticker?.cancel();
    _lastTickMs = 0;
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  void _fail(String message) {
    _ticker?.cancel();
    state = state.copyWith(phase: OnlinePhase.failed, failure: message);
  }

  Future<void> _run(Future<void> Function() body) async {
    final session = _session;
    try {
      await body();
    } catch (e) {
      debugPrint('online: $e');
      if (session != _session) return; // about a room we already left
      _fail(
        e is OnlineFailure
            ? e.message
            : 'Something went wrong. Please try again.',
      );
    }
  }

  // ---------- entering a room ----------

  Future<void> hostRoom({
    required String name,
    required String avatarId,
    required String topicId,
    required Duration duration,
  }) => _host((uid, stillWanted) async {
    final repo = ref.read(questionRepositoryProvider);
    await repo.refresh(); // so the room gets the newest questions
    final pack = await repo.getPack(topicId);
    if (!stillWanted()) return null;
    final code = await _service.createRoom(
      host: OnlineSeat(uid: uid, name: name, avatarId: avatarId),
      topicId: topicId,
      // The version of the questions we really have, not of the topic list:
      // it decides which answer keys the server uses.
      contentVersion: '${pack.version}',
      duration: duration,
    );
    return (code: code, pool: pack.questions);
  });

  /// Like [hostRoom], but both players get questions from the host's notes.
  Future<void> hostNotesRoom({
    required String name,
    required String avatarId,
    required RoomNotes notes,
    required Duration duration,
  }) => _host((uid, _) async {
    final playable = notes.playable;
    if (playable == null) {
      throw const OnlineFailure(
        OnlineFailureKind.denied,
        "These notes can't be played online. Please try another one.",
      );
    }
    final code = await _service.createNotesRoom(
      host: OnlineSeat(uid: uid, name: name, avatarId: avatarId),
      notes: playable,
      duration: duration,
    );
    return (code: code, pool: playable.questions);
  });

  /// Opens a room with [create] and sits down in it. [create] returns null
  /// when the player gave up before anything was made.
  Future<void> _host(
    Future<({String code, List<Question> pool})?> Function(
      String uid,
      bool Function() stillWanted,
    )
    create,
  ) async {
    _reset();
    state = _initial;
    final session = _session;
    await _run(() async {
      final uid = await ref.read(uidProvider.future);
      final made = await create(uid, () => session == _session);
      if (made == null) return;
      if (session != _session) return _giveBack(made.code, isHost: true);
      _pool = made.pool;
      _isHost = true;
      await _enter(made.code, uid);
    });
  }

  /// Checks everything first and takes the seat last, so a friend who can't
  /// play never blocks the room.
  Future<void> joinRoom({
    required String code,
    required String name,
    required String avatarId,
  }) async {
    _reset();
    state = _initial;
    final session = _session;
    await _run(() async {
      final uid = await ref.read(uidProvider.future);
      final clean = code.trim().toUpperCase();
      final room = await _service.findRoom(clean);
      _checkCanJoin(room, uid);
      final pool = await _loadGuestPool(room);
      if (session != _session) return;
      await _service.joinRoom(
        clean,
        OnlineSeat(uid: uid, name: name, avatarId: avatarId),
      );
      if (session != _session) return _giveBack(clean, isHost: false);
      _pool = pool;
      await _enter(clean, uid);
    });
  }

  void _checkCanJoin(OnlineRoom room, String uid) {
    if (room.host.uid == uid) {
      throw const OnlineFailure(
        OnlineFailureKind.denied,
        'This is your own room. Send the code to a friend.',
      );
    }
    if (room.guest != null || room.currentRoundId != null) {
      throw const OnlineFailure(
        OnlineFailureKind.roomFull,
        'That room is full. Ask your friend for a new code.',
      );
    }
    final lostAt = room.presence[room.host.uid];
    if (lostAt is int && _service.serverNowMs - lostAt > hostGoneAfterMs) {
      throw const OnlineFailure(
        OnlineFailureKind.roomNotFound,
        'Your friend has left that room. Ask them for a new code.',
      );
    }
  }

  /// The player gave up while the server was still answering, so nobody is
  /// waiting for this room any more.
  Future<void> _giveBack(String code, {required bool isHost}) async {
    debugPrint('online: giving back room $code');
    try {
      await _service.leaveRoom(
        code,
        isHost: isHost,
        exit: RoomExit.beforeStart,
      );
    } catch (e) {
      debugPrint('online: could not give back $code: $e');
    }
  }

  Future<void> _enter(String code, String uid) async {
    final session = _session;
    state = OnlineMatchState(
      phase: OnlinePhase.lobby,
      myUid: uid,
      code: code,
      nowMs: _service.serverNowMs,
    );
    await _service.goOnline(code);
    if (session != _session) return; // left meanwhile; leave() did the rest
    _connSub = _service.watchConnection(code).listen((c) {
      debugPrint(
        'online: connection=$c at ${DateTime.now().toIso8601String()}',
      );
      state = state.copyWith(connected: c);
    });
    _roomSub = _service
        .watchRoom(code)
        .listen(
          _onRoom,
          onError: (Object e) => debugPrint('online: room stream error $e'),
        );
    _startTicker();
  }

  Future<void> leave() async {
    final code = state.code;
    final isHost = _isHost;
    final exit = state.phase == OnlinePhase.finished
        ? RoomExit.afterMatch
        : state.room?.currentRoundId == null
        ? RoomExit.beforeStart
        : RoomExit.duringMatch;
    _reset();
    state = _initial;
    if (code == null) return;
    try {
      await _service.leaveRoom(code, isHost: isHost, exit: exit);
    } catch (e) {
      debugPrint('online: leave failed $e');
    }
  }

  /// The guest taps "I'm ready": commit a deck for the host's pending round.
  void readyUp() {
    _readyRequested = true;
    final room = state.room;
    if (room != null) unawaited(_run(() => _drive(room)));
  }

  /// The host taps "Start": allowed once both players are ready.
  void hostStart() {
    _startRequested = true;
    final room = state.room;
    if (room != null) unawaited(_run(() => _drive(room)));
  }

  // ---------- reacting to the room ----------

  void _onRoom(OnlineRoom? room) {
    if (state.phase == OnlinePhase.failed) return;
    if (room == null) {
      _onRoomGone();
      return;
    }
    // My own presence shows a lost-time, yet I am connected: it was a false
    // alarm (or I am back), so say "online" again.
    final mine = room.presence[state.myUid];
    if (mine is int && state.connected && !_healing) {
      _healing = true;
      _service
          .markOnline(room.code)
          .catchError((Object e) => debugPrint('online: heal failed $e'))
          .whenComplete(() => _healing = false);
    }

    if (_beginAgain(room)) return;
    state = state.copyWith(room: room);
    _checkAgain();
    unawaited(_run(() => _drive(room)));
  }

  void _onRoomGone() {
    // Before the first snapshot this only means "not loaded yet".
    if (state.room == null) return;
    // The friend left last and tidied up. Keep showing the result.
    if (state.phase == OnlinePhase.finished) {
      _ticker?.cancel();
      state = state.copyWith(roomGone: true, again: const TugAgain());
      return;
    }
    if (state.phase != OnlinePhase.playing) {
      return _fail('Your friend closed the room.');
    }
    // We were offline when the match ended. Show the result if time is up.
    _tick();
    if (state.phase != OnlinePhase.finished) {
      _fail('The match is over and your friend has left.');
    }
  }

  /// The guest needs the same version of the questions as the host. If it
  /// differs, new content may have come out while this app was open.
  Future<List<Question>> _loadGuestPool(OnlineRoom room) async {
    if (room.notes != null) return _service.loadNotes(room);
    final repo = ref.read(questionRepositoryProvider);
    final wanted = int.tryParse(room.contentVersion) ?? 0;

    Future<QuestionPack?> load() async {
      try {
        return await repo.getPack(room.topicId);
      } on QuestionDataException {
        return null; // a topic this phone doesn't know (yet)
      }
    }

    var pack = await load();
    if (pack?.version != wanted) {
      await repo.refresh();
      pack = await load();
    }
    if (pack != null && pack.version == wanted) return pack.questions;

    throw OnlineFailure(
      OnlineFailureKind.unknown,
      pack != null && pack.version > wanted
          ? "Your friend's questions are out of date. Ask them to make a new "
                'room.'
          : 'We could not get the newest questions. Check your internet and '
                'try again.',
    );
  }

  Future<void> _drive(OnlineRoom room) async {
    final s = state;
    if (s.phase == OnlinePhase.failed || s.phase == OnlinePhase.finished) {
      return;
    }
    final me = s.myUid;
    final isHost = room.host.uid == me;
    final guest = room.guest;
    final session = _session;
    // The friend left: a tap on Start was meant for them, not the next one.
    if (guest == null) _startRequested = false;

    if (s.phase == OnlinePhase.lobby && guest != null) {
      state = s.copyWith(phase: OnlinePhase.preparing);
    }

    // The host opens the round as soon as a guest has arrived, so the guest can
    // see it, and is ready at once. The guest waits until "I'm ready" is tapped.
    if (_myRoundId == null && !_creating) {
      String? rid;
      if (isHost && guest != null) rid = newRoundId();
      // Already ready: this guest left and came back.
      if (!isHost &&
          (_readyRequested || room.readyUids.contains(me)) &&
          room.pendingRoundId != null) {
        rid = room.pendingRoundId;
      }
      if (rid != null) {
        _creating = true;
        final deck = await _prepareDeck(room, rid);
        if (session != _session) return;
        _deck = deck;
        if (!room.readyUids.contains(me)) {
          await _service.markReady(room.code, rid);
          if (session != _session) return;
        }
        _myRoundId = rid;
      }
    }

    // The host starts only after tapping "Start", and only with both ready.
    final rid = _myRoundId;
    if (isHost &&
        rid != null &&
        _startRequested &&
        !_startSent &&
        guest != null &&
        room.currentRoundId == null &&
        room.readyUids.contains(me) &&
        room.readyUids.contains(guest.uid)) {
      _startSent = true;
      await _service.startRound(room.code, rid);
    }

    if (rid != null &&
        state.phase == OnlinePhase.preparing &&
        room.currentRoundId == rid &&
        room.startAtMs != null) {
      _turn = 1;
      _lastTapMs = 0;
      state = state.copyWith(
        phase: OnlinePhase.playing,
        question: _deck!.forTurn(1),
      );
    }
  }

  /// The deck this player already committed for the round, or a new one.
  Future<OnlineDeck> _prepareDeck(OnlineRoom room, String rid) async {
    if (!_isHost) {
      final mine = await _service.loadDeck(room.code, rid);
      if (mine.isNotEmpty) {
        return OnlineDeck.fromEntries(_pool, mine) ??
            (throw const OnlineFailure(
              OnlineFailureKind.unknown,
              'Your questions changed. Please make a new room.',
            ));
      }
    }
    final deck = OnlineDeck.build(
      _pool,
      Duration(milliseconds: room.durationMs),
    );
    try {
      await _service.commitDeck(room.code, rid, deck);
    } on OnlineFailure catch (e) {
      if (e.kind != OnlineFailureKind.denied) rethrow;
      // Nearly always: this topic version has no answer keys on the server.
      throw const OnlineFailure(
        OnlineFailureKind.denied,
        "This topic can't be played online yet. Please try another one.",
      );
    }
    return deck;
  }

  // ---------- the clock ----------

  void _tick() {
    final wall = DateTime.now().millisecondsSinceEpoch;
    if (_lastTickMs != 0 && wall - _lastTickMs > 1500) {
      debugPrint(
        'online: ticker gap ${wall - _lastTickMs} ms (app was frozen)',
      );
    }
    _lastTickMs = wall;
    final now = _service.serverNowMs;
    var s = state.copyWith(nowMs: now);
    final view = s.view;
    if (s.phase == OnlinePhase.playing && view != null && view.isFinal(now)) {
      s = s.copyWith(phase: OnlinePhase.finished);
      _ticker?.cancel();
    }
    state = s;
    _maybeBlowWhistle();
    _checkAgain();
  }

  // ---------- tug again ----------

  /// The player taps "Tug again". The next round starts by itself once the
  /// friend has tapped it too, whoever is first.
  void tugAgain() {
    final s = state;
    final room = s.room;
    if (s.phase != OnlinePhase.finished ||
        room == null ||
        s.again.asked ||
        s.friendLeft) {
      return;
    }
    final now = _service.serverNowMs;
    state = s.copyWith(
      nowMs: now,
      again: TugAgain(asked: true, askedAtMs: now),
    );
    _startTicker();
    unawaited(_askAgain(room));
  }

  /// Hands in a new deck for the next round, then says "I'm ready".
  Future<void> _askAgain(OnlineRoom room) async {
    final session = _session;
    final rid = room.againRoundId;
    try {
      // An earlier tap may have got through without us hearing back.
      final mine = await _service.loadDeck(room.code, rid);
      if (session != _session) return;
      var deck = OnlineDeck.fromEntries(_pool, mine);
      if (deck == null) {
        deck = OnlineDeck.build(_pool, Duration(milliseconds: room.durationMs));
        await _service.commitDeck(room.code, rid, deck);
        if (session != _session) return;
      }
      _againRid = rid;
      _againDeck = deck;
      if (!(state.room?.againUids.contains(state.myUid) ?? false)) {
        await _service.markReady(room.code, rid);
      }
    } catch (e) {
      debugPrint('online: tug again failed: $e');
      if (session != _session || state.phase != OnlinePhase.finished) return;
      _ticker?.cancel();
      state = state.copyWith(
        again: const TugAgain(problem: 'That did not work. Please try again.'),
      );
    }
  }

  /// Runs the 3-2-1 while both players want to and are here. The host's phone
  /// sends the start when it runs out.
  void _checkAgain() {
    final s = state;
    final room = s.room;
    if (s.phase != OnlinePhase.finished || room == null || !s.again.asked) {
      return;
    }
    final go =
        s.friendWantsAgain &&
        room.againUids.contains(s.myUid) &&
        _againDeck != null &&
        s.connected &&
        !s.opponentLost &&
        !s.friendLeft;
    if (!go) {
      _againStartsAtMs = null;
      if (s.again.countdown != null) _showCountdown(null);
      return;
    }
    final now = _service.serverNowMs;
    final left = (_againStartsAtMs ??= now + againCountdownMs) - now;
    _showCountdown(left <= 0 ? 0 : (left / 1000).ceil());
    if (left > 0 || !s.iAmHost || _againStartSent) return;

    _againStartSent = true;
    final session = _session;
    _service.startRound(room.code, _againRid!).catchError((Object e) {
      debugPrint('online: could not start the next round: $e');
      if (session != _session) return;
      _againStartSent = false;
      _againStartsAtMs = null; // count down once more, then try again
    });
  }

  void _showCountdown(int? value) {
    final again = state.again;
    if (again.countdown == value) return;
    state = state.copyWith(
      again: TugAgain(
        asked: again.asked,
        askedAtMs: again.askedAtMs,
        countdown: value,
      ),
    );
  }

  /// The next round has started: go from the result back into the match.
  bool _beginAgain(OnlineRoom room) {
    final rid = _againRid;
    final deck = _againDeck;
    if (state.phase != OnlinePhase.finished ||
        rid == null ||
        deck == null ||
        room.currentRoundId != rid ||
        room.startAtMs == null) {
      return false;
    }
    _myRoundId = rid;
    _deck = deck;
    _clearAgain();
    _turn = 1;
    _lastTapMs = 0;
    _whistleBusy = false;
    state = state.copyWith(
      phase: OnlinePhase.playing,
      room: room,
      question: deck.forTurn(1),
      nowMs: _service.serverNowMs,
      again: const TugAgain(),
    );
    _startTicker();
    return true;
  }

  /// The opponent's connection has been down long enough: end the match.
  void _maybeBlowWhistle() {
    final s = state;
    final view = s.view;
    final rid = _myRoundId;
    final code = s.code;
    if (s.phase != OnlinePhase.playing ||
        view == null ||
        rid == null ||
        code == null) {
      return;
    }
    if (!s.connected ||
        _whistleBusy ||
        view.endedEarly ||
        !view.isPlaying(s.nowMs)) {
      return;
    }
    final due = whistleDueAtMs(s.opponentPresence);
    if (due == null || s.nowMs < due + 500) return;

    _whistleBusy = true;
    _service
        .endRoundEarly(code, rid)
        .catchError((Object e) => debugPrint('online: whistle refused $e'))
        .whenComplete(
          () => Future<void>.delayed(
            const Duration(seconds: 2),
            () => _whistleBusy = false,
          ),
        );
  }

  // ---------- the player's taps ----------

  /// Returns true when the tap was accepted, so the screen can show feedback.
  bool answer(Answer submitted) {
    final s = state;
    final view = s.view;
    final question = s.question;
    final rid = _myRoundId;
    final deck = _deck;
    final code = s.code;
    if (s.phase != OnlinePhase.playing ||
        !s.connected ||
        view == null ||
        question == null ||
        rid == null ||
        deck == null ||
        code == null) {
      return false;
    }
    if (!view.isPlaying(_service.serverNowMs)) return false;

    final tapMs = DateTime.now().millisecondsSinceEpoch;
    if (tapMs - _lastTapMs < tapLockMs) return false;
    if (_turn >= deck.questions.length) return false;
    _lastTapMs = tapMs;

    final turn = _turn;
    _turn++;
    state = s.copyWith(question: deck.forTurn(_turn));

    // A wrong answer sends nothing: only a correct one can earn a point card.
    if (!question.isCorrect(submitted)) return true;
    final Object? pick = submitted is ChoiceAnswer
        ? submitted.index
        : submitted is TypedAnswer
        ? encodeTypedAnswer(submitted.text)
        : null;
    if (pick == null) return true;

    _writes = _writes.then((_) async {
      try {
        await _service.submitAnswer(code, rid, turn, pick);
        await _service.claimPoint(code, rid, turn);
      } catch (e) {
        debugPrint('online: turn $turn not scored: $e');
      }
    });
    return true;
  }
}

final onlineMatchProvider =
    NotifierProvider<OnlineMatchNotifier, OnlineMatchState>(
      OnlineMatchNotifier.new,
    );
