import '../models/question.dart';
import 'online_deck.dart';
import 'room_notes.dart';

class OnlineSeat {
  final String uid;
  final String name;
  final String avatarId;
  const OnlineSeat({
    required this.uid,
    required this.name,
    required this.avatarId,
  });
}

/// What a notes room says about itself; the questions are loaded separately.
typedef RoomNotesInfo = ({String name, String subjectId, int count});

/// Everything the room says right now, as one snapshot.
class OnlineRoom {
  final String code;
  final String topicId; // the room code when [notes] is set
  final String contentVersion; // empty when [notes] is set

  /// Set when the room plays the host's own notes instead of a topic.
  final RoomNotesInfo? notes;
  final int durationMs;
  final OnlineSeat host; // seat 1, shown on the left
  final OnlineSeat? guest; // seat 2, shown on the right
  /// uid -> true (online) or the time (ms) the connection was lost.
  final Map<String, Object?> presence;

  /// A round that exists but has not started yet (see the design note).
  final String? pendingRoundId;
  final Set<String> readyUids; // who is ready for the pending round
  final String? currentRoundId;
  final int? startAtMs;
  final int? endedAtMs;

  /// The name of the next round in this room. Both phones work out the same
  /// name, so tapping "Tug again" together can't open two rounds.
  final String againRoundId;
  final Set<String> againUids; // who tapped "Tug again"
  final Set<String> leftUids; // who went home (not just a lost connection)

  /// uid -> number of point cards in the current round.
  final Map<String, int> points;

  const OnlineRoom({
    required this.code,
    required this.topicId,
    required this.contentVersion,
    this.notes,
    required this.durationMs,
    required this.host,
    this.guest,
    this.presence = const {},
    this.pendingRoundId,
    this.readyUids = const {},
    this.currentRoundId,
    this.startAtMs,
    this.endedAtMs,
    this.againRoundId = 'again2',
    this.againUids = const {},
    this.leftUids = const {},
    this.points = const {},
  });

  int pointsOf(String uid) => points[uid] ?? 0;
}

enum OnlineFailureKind {
  roomNotFound,
  roomFull,
  notSignedIn,
  denied, // the rules refused a write
  network,
  unknown,
}

class OnlineFailure implements Exception {
  final OnlineFailureKind kind;
  final String message;
  const OnlineFailure(this.kind, this.message);
  @override
  String toString() => 'OnlineFailure($kind): $message';
}

/// The menu the match code orders from. No Firebase in here.
/// When a player leaves, which decides what is cleaned up. The rules check it.
enum RoomExit {
  /// The host's leaving deletes the room; the friend only frees their seat.
  beforeStart,

  /// Everything stays, so the other player can finish the match.
  duringMatch,

  /// The last player to leave deletes the room.
  afterMatch,
}

abstract interface class OnlineRoomService {
  /// The server's clock in ms (phone clock plus the measured offset).
  int get serverNowMs;

  /// True while this phone can reach the database. The library's own flag can
  /// be a false alarm, so a "false" is verified with one real write.
  Stream<bool> watchConnection(String code);

  /// Writes presence = true (also repairs a false lost-time).
  Future<void> markOnline(String code);

  /// Creates the room, takes seat 1, returns the room code.
  Future<String> createRoom({
    required OnlineSeat host,
    required String topicId,
    required String contentVersion,
    required Duration duration,
  });

  /// Like [createRoom], but for the host's own notes: the questions are copied
  /// into the room before the code is returned. Pass [RoomNotes.playable].
  Future<String> createNotesRoom({
    required OnlineSeat host,
    required RoomNotes notes,
    required Duration duration,
  });

  /// The questions copied into a notes room.
  Future<List<Question>> loadNotes(OnlineRoom room);

  /// Looks at a room without joining it. Throws roomNotFound.
  Future<OnlineRoom> findRoom(String code);

  /// Takes seat 2. Check the room with [findRoom] first.
  Future<void> joinRoom(String code, OnlineSeat guest);

  /// Null once the room is closed (the host gave up seat 1).
  Stream<OnlineRoom?> watchRoom(String code);

  /// Sets presence to true and registers "stamp the time if I drop".
  Future<void> goOnline(String code);

  /// Stops watching the connection and marks us as gone (a lost-time), so the
  /// opponent can end the match after the usual wait. [exit] decides what else
  /// is cleaned up.
  Future<void> leaveRoom(
    String code, {
    required bool isHost,
    required RoomExit exit,
  });

  Future<void> commitDeck(String code, String roundId, OnlineDeck deck);

  /// The deck I already committed for this round (turn -> question id), or
  /// empty. A committed deck can't be replaced.
  Future<Map<int, String>> loadDeck(String code, String roundId);
  Future<void> markReady(String code, String roundId);

  /// Host only. Needs both players ready.
  Future<void> startRound(String code, String roundId);

  /// Two separate writes, because the rules see data from before an update.
  Future<void> submitAnswer(String code, String roundId, int turn, Object pick);
  Future<void> claimPoint(String code, String roundId, int turn);

  /// Blow the whistle: only accepted when the opponent was lost long enough.
  Future<void> endRoundEarly(String code, String roundId);
}
