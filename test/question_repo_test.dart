import 'dart:async';

import 'package:edtug/core/models/question.dart';
import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';
import 'package:edtug/core/repositories/question_repo.dart';
import 'package:edtug/data/firestore_question_repo.dart';
import 'package:edtug/data/local_question_repo.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/providers/question_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _index = 'content/index';
const _pack = 'packs/math_add';

Map<String, dynamic> _indexDoc(int version, {String name = 'Add'}) => {
  'subjects': [
    {'id': 'math', 'name': 'Math', 'order': 1, 'iconKey': 'math'},
  ],
  'topics': [
    {
      'id': 'math_add',
      'subject': 'math',
      'name': name,
      'order': 1,
      'questionCount': 1,
      'contentVersion': version,
    },
  ],
};

Map<String, dynamic> _packDoc(int version) => {
  'contentVersion': version,
  'questions': [
    {
      'id': 'q$version',
      'subject': 'math',
      'topic': 'math_add',
      'question': '?',
      'options': ['a', 'b', 'c', 'd'],
      'correctIndex': 0,
    },
  ],
};

/// The copy inside the app: version 1, topic name "Bundled".
class _Bundled extends QuestionRepository {
  @override
  Future<List<Subject>> getSubjects() async => [
    Subject.fromJson(
      (_indexDoc(1)['subjects'] as List).first as Map<String, dynamic>,
    ),
  ];

  @override
  Future<List<Topic>> getTopics(String subjectId) async => [
    Topic.fromJson(
      (_indexDoc(1, name: 'Bundled')['topics'] as List).first
          as Map<String, dynamic>,
    ),
  ];

  @override
  Future<QuestionPack> getPack(String topicId) async =>
      const QuestionPack(version: 1, questions: <Question>[]);
}

void main() {
  late Map<String, Map<String, dynamic>> server, phone;
  late bool online;
  Completer<void>? slow;
  late List<String> downloads;
  late FirestoreQuestionRepository repo;

  FirestoreQuestionRepository build() => FirestoreQuestionRepository(
    fallback: _Bundled(),
    serverTimeout: const Duration(milliseconds: 200),
    read: (path, {required saved}) async {
      if (saved) return phone[path] ?? (throw StateError('not saved'));
      downloads.add(path);
      await slow?.future;
      if (!online) throw StateError('offline');
      // Firestore keeps what it downloads.
      return phone[path] = server[path]!;
    },
  );

  setUp(() {
    server = {_index: _indexDoc(2), _pack: _packDoc(2)};
    phone = {};
    online = true;
    slow = null;
    downloads = [];
    repo = build();
  });
  tearDown(() => repo.dispose());

  Future<String> topicName() async =>
      (await repo.getTopics('math')).single.name;

  group('the list of topics', () {
    test('first start: from the server', () async {
      expect(await topicName(), 'Add');
      expect(downloads, [_index]);
    });

    test('slow internet: the saved list shows without waiting', () async {
      phone[_index] = _indexDoc(1, name: 'Saved');
      slow = Completer();
      expect(await topicName(), 'Saved');
      slow!.complete();
    });

    test('then the newer list arrives and is announced', () async {
      phone[_index] = _indexDoc(1, name: 'Saved');
      final changed = repo.changes.first;
      expect(await topicName(), 'Saved');
      await changed;
      expect(await topicName(), 'Add');
    });

    test('offline: the saved list stays', () async {
      phone[_index] = _indexDoc(1, name: 'Saved');
      online = false;
      expect(await topicName(), 'Saved');
      await pumpEventQueue();
      expect(await topicName(), 'Saved');
    });

    test('offline with nothing saved: the bundled list', () async {
      online = false;
      expect(await topicName(), 'Bundled');
    });

    test('back online: the bundled list is replaced', () async {
      online = false;
      expect(await topicName(), 'Bundled');
      online = true;
      final changed = repo.changes.first;
      await repo.refresh();
      await changed;
      expect(await topicName(), 'Add');
    });

    test('a damaged list from the server does not replace a good one', () async {
      phone[_index] = _indexDoc(1, name: 'Saved');
      server[_index] = {'subjects': 'oops'};
      await topicName();
      await repo.refresh();
      expect(await topicName(), 'Saved');
    });

    test('the server never answers: bundled after the time limit', () async {
      slow = Completer();
      expect(await topicName(), 'Bundled');
    });
  });

  group('the questions of a topic', () {
    test('saved and current: no download', () async {
      phone = {_index: _indexDoc(2), _pack: _packDoc(2)};
      expect((await repo.getPack('math_add')).version, 2);
      expect(downloads, isNot(contains(_pack)));
    });

    test('saved but old: the new version is downloaded', () async {
      phone = {_index: _indexDoc(2), _pack: _packDoc(1)};
      expect((await repo.getPack('math_add')).version, 2);
      expect(downloads, contains(_pack));
    });

    test('old and offline: reports its real version', () async {
      phone = {_index: _indexDoc(2), _pack: _packDoc(1)};
      online = false;
      final pack = await repo.getPack('math_add');
      expect(pack.version, 1);
      expect(pack.questions.single.id, 'q1');
    });

    test('after a failed download the next match starts at once', () async {
      phone = {_index: _indexDoc(2), _pack: _packDoc(1)};
      online = false;
      await repo.getPack('math_add');
      await repo.getPack('math_add');
      expect(downloads.where((d) => d == _pack), hasLength(1));
    });

    test('nothing saved and offline: the bundled questions', () async {
      online = false;
      expect((await repo.getPack('math_add')).version, 1);
    });

    test('new content while the app is open is found by a refresh', () async {
      expect((await repo.getPack('math_add')).version, 2);
      server = {_index: _indexDoc(3), _pack: _packDoc(3)};
      expect((await repo.getPack('math_add')).version, 2);
      await repo.refresh();
      expect((await repo.getPack('math_add')).version, 3);
    });
  });

  test('the topics on screen update by themselves', () async {
    phone[_index] = _indexDoc(1, name: 'Saved');
    final box = ProviderContainer(
      retry: (_, _) => null,
      overrides: [questionRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(box.dispose);
    final seen = <String>[];
    box.listen(topicsProvider('math'), (_, next) {
      // What `.when` shows: the old list stays while the new one loads.
      final list = next.value;
      if (list != null && (seen.isEmpty || seen.last != list.single.name)) {
        seen.add(list.single.name);
      }
    });
    await pumpEventQueue();
    expect(seen, ['Saved', 'Add']);
  });

  group('the files inside the app', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final local = LocalQuestionRepository();

    test('every topic loads, with the version from index.json', () async {
      var topics = 0;
      for (final s in await local.getSubjects()) {
        for (final t in await local.getTopics(s.id)) {
          final pack = await local.getPack(t.id);
          expect(pack.version, t.contentVersion, reason: t.id);
          expect(pack.questions, hasLength(t.questionCount), reason: t.id);
          topics++;
        }
      }
      expect(topics, greaterThan(0));
    });

    test('an unknown topic is refused', () {
      expect(
        local.getPack('nope'),
        throwsA(isA<QuestionDataException>()),
      );
    });
  });
}
