import 'dart:math' show max;

import '../models/question.dart';
import 'online_room.dart';
import 'online_round_view.dart';

enum OnlinePhase { starting, lobby, preparing, playing, finished, failed }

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

  const OnlineMatchState({
    required this.phase,
    this.myUid = '',
    this.code,
    this.room,
    this.question,
    this.nowMs = 0,
    this.connected = true,
    this.failure,
  });

  OnlineMatchState copyWith({
    OnlinePhase? phase,
    OnlineRoom? room,
    Question? question,
    int? nowMs,
    bool? connected,
    String? failure,
  }) => OnlineMatchState(
    phase: phase ?? this.phase,
    myUid: myUid,
    code: code,
    room: room ?? this.room,
    question: question ?? this.question,
    nowMs: nowMs ?? this.nowMs,
    connected: connected ?? this.connected,
    failure: failure ?? this.failure,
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

  /// Milliseconds until I may end the match early, or null if the opponent is fine.
  int? get whistleInMs {
    final due = whistleDueAtMs(opponentPresence);
    return due == null ? null : max(0, due - nowMs);
  }
}
