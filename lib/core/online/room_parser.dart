import 'online_room.dart';

/// Firebase returns Map<Object?, Object?>; this makes it a plain string map.
Map<String, Object?>? asStringMap(Object? v) =>
    v is Map ? {for (final e in v.entries) e.key.toString(): e.value} : null;

String? _str(Object? v) => v is String ? v : null;
int? _int(Object? v) => v is num ? v.toInt() : null;

/// Keys like 1, 2, 3 come back as a List (slot 0 empty), so count real entries.
int _countChildren(Object? v) {
  if (v is Map) return v.length;
  if (v is List) return v.where((e) => e != null).length;
  return 0;
}

OnlineSeat? _seat(Object? raw) {
  final m = asStringMap(raw);
  final uid = _str(m?['uid']);
  final name = _str(m?['name']);
  final avatar = _str(m?['avatar']);
  if (uid == null || name == null || avatar == null) return null;
  return OnlineSeat(uid: uid, name: name, avatarId: avatar);
}

/// Raw data of rooms/{code} -> OnlineRoom. Null when the room is missing,
/// not finished being created yet, or of a kind this app doesn't know.
OnlineRoom? parseRoom(String code, Object? raw) {
  final root = asStringMap(raw);
  final meta = asStringMap(root?['meta']);
  if (root == null || meta == null) return null;

  RoomNotesInfo? notes;
  switch (meta['source']) {
    case 'builtin':
      break;
    case 'private':
      final name = _str(meta['name']);
      final subject = _str(meta['subject']);
      final count = _int(meta['count']);
      if (name == null || subject == null || count == null) return null;
      notes = (name: name, subjectId: subject, count: count);
    default:
      return null;
  }

  final topic = notes == null ? _str(meta['topic']) : code;
  final version = notes == null ? _str(meta['version']) : '';
  final duration = _int(meta['duration']);
  final seats = asStringMap(root['seats']);
  final host = _seat(seats?['p1']);
  if (topic == null || version == null || duration == null || host == null) {
    return null;
  }

  final presence = <String, Object?>{};
  for (final e in (asStringMap(root['presence']) ?? {}).entries) {
    final v = e.value;
    if (v == true) presence[e.key] = true;
    if (v is num) presence[e.key] = v.toInt();
  }

  // A round with no startAt yet is "pending": the guest commits a deck for it.
  // If there are several, prefer the one the host is already ready in.
  final rounds = asStringMap(root['rounds']) ?? {};
  String? pending;
  Set<String> pendingReady = {};
  for (final e in rounds.entries) {
    final r = asStringMap(e.value);
    if (r == null || r['startAt'] != null) continue;
    final ready = (asStringMap(r['ready']) ?? {}).keys.toSet();
    final better = pending == null ||
        (ready.contains(host.uid) && !pendingReady.contains(host.uid));
    if (better) {
      pending = e.key;
      pendingReady = ready;
    }
  }

  // Rounds that really started; the next one is called again2, again3...
  final started = rounds.values
      .where((r) => asStringMap(r)?['startAt'] != null)
      .length;
  final againId = 'again${started + 1}';
  final again = asStringMap(asStringMap(rounds[againId])?['ready']);

  final current = _str(root['currentRound']);
  final currentRound = current == null ? null : asStringMap(rounds[current]);
  final pointsRaw = current == null
      ? null
      : asStringMap(asStringMap(root['points'])?[current]);

  return OnlineRoom(
    code: code,
    topicId: topic,
    contentVersion: version,
    notes: notes,
    durationMs: duration,
    host: host,
    guest: _seat(seats?['p2']),
    presence: presence,
    pendingRoundId: pending,
    readyUids: pendingReady,
    currentRoundId: current,
    startAtMs: _int(currentRound?['startAt']),
    endedAtMs: _int(currentRound?['endedAt']),
    againRoundId: againId,
    againUids: {...?again?.keys},
    leftUids: {...?asStringMap(root['left'])?.keys},
    points: {
      for (final e in (pointsRaw ?? {}).entries) e.key: _countChildren(e.value),
    },
  );
}