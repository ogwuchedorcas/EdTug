import 'dart:math' show max;

import '../models/question.dart';
import 'online_constants.dart';
import 'online_room.dart';
import 'online_round_view.dart';

enum OnlinePhase { starting, lobby, preparing, playing, finished, failed }

/// "Tug again" on the result screen, as seen by this phone.
class TugAgain {
  final bool asked; // I tapped the button
  final int askedAtMs;
  final int? countdown; // 3, 2, 1, then 0 for "Go!"; null = not counting
  final String? problem; // the tap didn't get through
  const TugAgain({
    this.asked = false,
    this.askedAtMs = 0,
    this.countdown,
    this.problem,
  });
}

/// Everything a screen needs. Pure data: no Firebase, no Flutter.
class OnlineMatchState {
  final OnlinePhase phase;
  final String myUid;
  final String? code;
  final OnlineRoom? room;
  final Question? question; // my current question
  final int nowMs; // server-corrected clock, refreshed every 250 ms
  final bool connected; // is MY phone connected?
  final String? failure;
  final TugAgain again;
  final bool roomGone; // the friend left last and deleted the room

  const OnlineMatchState({
    required this.phase,
    this.myUid = '',
    this.code,
    this.room,
    this.question,
    this.nowMs = 0,
    this.connected = true,
    this.failure,
    this.again = const TugAgain(),
    this.roomGone = false,
  });

  OnlineMatchState copyWith({
    OnlinePhase? phase,
    OnlineRoom? room,
    Question? question,
    int? nowMs,
    bool? connected,
    String? failure,
    TugAgain? again,
    bool? roomGone,
  }) => OnlineMatchState(
    phase: phase ?? this.phase,
    myUid: myUid,
    code: code,
    room: room ?? this.room,
    question: question ?? this.question,
    nowMs: nowMs ?? this.nowMs,
    connected: connected ?? this.connected,
    failure: failure ?? this.failure,
    again: again ?? this.again,
    roomGone: roomGone ?? this.roomGone,
  );

  bool get iAmHost => room != null && room!.host.uid == myUid;
  OnlineSeat? get me => iAmHost ? room?.host : room?.guest;
  OnlineSeat? get opponent => iAmHost ? room?.guest : room?.host;

  int get myPoints => room?.pointsOf(myUid) ?? 0;
  int get opponentPoints {
    final o = opponent;
    return o == null ? 0 : (room?.pointsOf(o.uid) ?? 0);
  }

  /// Rope from MY side: positive = I am ahead.
  int get myLead => myPoints - opponentPoints;

  OnlineRoundView? get view {
    final r = room;
    final start = r?.startAtMs;
    if (r == null || start == null) return null;
    final g = r.guest;
    return OnlineRoundView(
      durationMs: r.durationMs,
      startAtMs: start,
      endedAtMs: r.endedAtMs,
      playerOnePoints: r.pointsOf(r.host.uid),
      playerTwoPoints: g == null ? 0 : r.pointsOf(g.uid),
    );
  }

  Duration get remaining => view?.remaining(nowMs) ?? Duration.zero;

  /// The opponent's presence: true, or the time their connection was lost.
  Object? get opponentPresence {
    final o = opponent;
    return o == null ? null : room?.presence[o.uid];
  }

  bool get opponentLost => opponentPresence is int;

  /// My friend went home, so they can't play another round here.
  bool get friendLeft =>
      roomGone || (room?.leftUids.contains(opponent?.uid) ?? false);
  bool get friendWantsAgain => room?.againUids.contains(opponent?.uid) ?? false;

  /// What the result screen says under the scores about "Tug again".
  String? get againMessage {
    final name = opponent?.name ?? 'Your friend';
    if (friendLeft) return '$name has left.';
    if (!connected) return 'You are offline. Reconnecting…';
    if (again.problem != null) return again.problem;
    if (opponentLost) {
      return again.asked
          ? '$name lost connection. You can wait or go home.'
          : '$name lost connection.';
    }
    if (!again.asked) {
      return friendWantsAgain ? '$name wants to tug again!' : null;
    }
    final waited = nowMs - again.askedAtMs;
    return !friendWantsAgain && waited >= againHintAfterMs
        ? "$name hasn't answered yet. You can keep waiting or go home."
        : null;
  }

  /// Milliseconds until I may end the match early, or null if the opponent is fine.
  int? get whistleInMs {
    final due = whistleDueAtMs(opponentPresence);
    return due == null ? null : max(0, due - nowMs);
  }
}
