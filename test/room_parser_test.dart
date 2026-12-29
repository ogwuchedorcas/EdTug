import 'package:edtug/core/online/room_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> room([Map<String, Object?> extra = const {}]) => {
  'meta': {
    'source': 'builtin', 'topic': 'math_add_subtract', 'version': '1',
    'keySet': 'builtin_math_add_subtract_1', 'duration': 120000,
    'host': 'alice', 'createdAt': 1000,
  },
  'seats': {'p1': {'uid': 'alice', 'name': 'Alice', 'avatar': 'fox'}},
  ...extra,
};

void main() {
  test('no data -> null', () => expect(parseRoom('K7P2QX', null), isNull));

  test('meta without a host seat yet -> null', () {
    expect(parseRoom('K7P2QX', {'meta': room()['meta']}), isNull);
  });

  test('a room for the host\'s own notes', () {
    final meta = {
      'source': 'private', 'keySet': 'K7P2QX', 'name': 'Plants',
      'subject': 'other', 'count': 6, 'duration': 30000,
      'host': 'alice', 'createdAt': 1000,
    };
    final r = parseRoom('K7P2QX', {...room(), 'meta': meta})!;
    expect(r.notes, (name: 'Plants', subjectId: 'other', count: 6));
    expect(parseRoom('K7P2QX', room())!.notes, isNull);
    for (final part in ['name', 'subject', 'count']) {
      final broken = {...meta}..remove(part);
      expect(parseRoom('K7P2QX', {...room(), 'meta': broken}), isNull);
    }
  });

  test('a kind of room this app does not know -> null', () {
    final r = room();
    (r['meta'] as Map)['source'] = 'later';
    expect(parseRoom('K7P2QX', r), isNull);
  });

  test('a waiting room: host only', () {
    final r = parseRoom('K7P2QX', room())!;
    expect(r.topicId, 'math_add_subtract');
    expect(r.contentVersion, '1');
    expect(r.durationMs, 120000);
    expect(r.host.name, 'Alice');
    expect(r.guest, isNull);
    expect(r.pendingRoundId, isNull);
    expect(r.currentRoundId, isNull);
  });

  test('guest seat and presence (online or lost-time)', () {
    final r = parseRoom('K7P2QX', room({
      'seats': {
        'p1': {'uid': 'alice', 'name': 'Alice', 'avatar': 'fox'},
        'p2': {'uid': 'bob', 'name': 'Bob', 'avatar': 'owl'},
      },
      'presence': {'alice': true, 'bob': 123456},
    }))!;
    expect(r.guest!.uid, 'bob');
    expect(r.presence['alice'], true);
    expect(r.presence['bob'], 123456);
  });

  test('the pending round is the one the host is ready in', () {
    final r = parseRoom('K7P2QX', room({
      'rounds': {
        'old1': {'ready': {'bob': true}},
        'new2': {'ready': {'alice': true}},
      },
    }))!;
    expect(r.pendingRoundId, 'new2');
    expect(r.readyUids, {'alice'});
  });

  test('a started round: startAt and point counts from a Map', () {
    final r = parseRoom('K7P2QX', room({
      'currentRound': 'r1',
      'rounds': {'r1': {'startAt': 5000, 'ready': {'alice': true, 'bob': true}}},
      'points': {'r1': {
        'alice': {'1': true, '3': true},
        'bob': {'2': true},
      }},
    }))!;
    expect(r.currentRoundId, 'r1');
    expect(r.startAtMs, 5000);
    expect(r.pendingRoundId, isNull);
    expect(r.pointsOf('alice'), 2);
    expect(r.pointsOf('bob'), 1);
  });

  test('point cards that Firebase returns as a List (slot 0 empty)', () {
    final r = parseRoom('K7P2QX', room({
      'currentRound': 'r1',
      'rounds': {'r1': {'startAt': 5000}},
      'points': {'r1': {'alice': [null, true, true]}},
    }))!;
    expect(r.pointsOf('alice'), 2);
    expect(r.pointsOf('bob'), 0);
  });

  test('endedAt is read when the whistle has blown', () {
    final r = parseRoom('K7P2QX', room({
      'currentRound': 'r1',
      'rounds': {'r1': {'startAt': 5000, 'endedAt': 9000}},
    }))!;
    expect(r.endedAtMs, 9000);
  });
}