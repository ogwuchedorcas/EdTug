import 'dart:io';

import 'package:edtug/core/app_info.dart';
import 'package:edtug/core/models/study_progress.dart';
import 'package:edtug/data/account_server_client.dart';
import 'package:edtug/providers/account_provider.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/providers/progress_provider.dart';
import 'package:edtug/providers/settings_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sign_in_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late FakeCloud cloud;
  late FakeProgressStore store;
  late FakeAuthService auth;
  late ProviderContainer container;
  late List<String?> passes; // what the server was sent
  late int Function() reply;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    cloud = FakeCloud();
    store = FakeProgressStore();
    auth = FakeAuthService('google-uid');
    passes = [];
    reply = () => 200;
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        profileUploaderProvider.overrideWithValue(cloud),
        progressStoreProvider.overrideWithValue(store),
        authServiceProvider.overrideWithValue(auth),
        accountServerProvider.overrideWith(
          (ref) => AccountServerClient(
            address: Uri.parse('https://example.com/api/delete-account'),
            auth: auth,
            newClient: () => MockClient((request) async {
              passes.add(request.headers['Authorization']);
              return http.Response('{}', reply());
            }),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    // The app is running: both syncs are listening, as in main.dart.
    container.listen(profileSyncProvider, (_, _) {});
    container.listen(progressSyncProvider, (_, _) {});
    await container.read(profileProvider.notifier).save(player('Sam'));
    container.read(progressProvider.notifier).matchFinished();
    await pumpEventQueue();
  });

  AccountActions actions() => container.read(accountActionsProvider);

  Future<void> expectLikeNew() async {
    await pumpEventQueue();
    expect(container.read(profileProvider).value, isNull);
    expect(container.read(progressProvider).goalDone, 0);
    expect(prefs.getKeys(), isNot(contains('profile.nickname')));
    expect(auth.currentUid, 'new-guest');
    // Nothing of the old player may end up in the new guest's account.
    expect(cloud.docs, isNot(contains('new-guest')));
    expect(store.docs, isNot(contains('new-guest')));
  }

  test('signing out saves first, then leaves a clean phone', () async {
    container.read(progressProvider.notifier).matchFinished(); // not sent yet
    await actions().signOut();
    expect(store.docs['google-uid']!.goalDone, 2);
    expect(cloud.docs['google-uid']!.nickname, 'Sam');
    await expectLikeNew();
  });

  test('signing out offline with unsent progress keeps the player', () async {
    store.offline = true;
    container.read(progressProvider.notifier).matchFinished();
    await expectLater(actions().signOut(), throwsStateError);
    expect(auth.currentUid, 'google-uid');
    expect(container.read(progressProvider).goalDone, 2);
    expect(container.read(profileProvider).value!.nickname, 'Sam');
  });

  test('signing back in brings everything back', () async {
    await actions().signOut();
    await expectLikeNew();
    auth.currentUid = 'google-uid';
    await container.read(profileProvider.notifier).syncWith('google-uid');
    await container.read(progressProvider.notifier).syncWith('google-uid');
    expect(container.read(profileProvider).value!.nickname, 'Sam');
    expect(container.read(progressProvider).goalDone, 1);
  });

  test('deleting leaves a clean phone', () async {
    await actions().deleteAccount();
    expect(passes, ['Bearer old-pass']);
    await expectLikeNew();
  });

  test('an old pass is replaced once', () async {
    reply = () => passes.length == 1 ? 401 : 200;
    await actions().deleteAccount();
    expect(passes, ['Bearer old-pass', 'Bearer new-pass']);
    await expectLikeNew();
  });

  test('already deleted counts as deleted', () async {
    auth.gone = true;
    reply = () => 401;
    await actions().deleteAccount();
    await expectLikeNew();
  });

  for (final (name, answer) in <(String, int Function())>[
    ('the server fails', () => 500),
    ('the pass is refused twice', () => 401),
    ('there is no internet', () => throw const SocketException('off')),
  ]) {
    test('nothing changes on the phone when $name', () async {
      reply = answer;
      await expectLater(
        actions().deleteAccount(),
        throwsA(isA<AccountDeleteFailure>()),
      );
      expect(auth.currentUid, 'google-uid');
      expect(container.read(profileProvider).value!.nickname, 'Sam');
      expect(container.read(progressProvider).goalDone, 1);
    });
  }

  test('settings are remembered, also after signing out', () async {
    container.read(settingsProvider.notifier).setMusic(false);
    container.read(settingsProvider.notifier).setReduceMotion(true);
    await actions().signOut();
    container.invalidate(settingsProvider); // like opening the app again
    final saved = container.read(settingsProvider);
    expect(saved.music, isFalse);
    expect(saved.reduceMotion, isTrue);
    expect(saved.soundEffects, isTrue);
  });

  test('the version on Help & about is the real one', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    final [name, build] = line.substring(8).trim().split('+');
    expect(appVersion, '$name ($build)');
  });

  test('forgetting progress leaves the starting values', () {
    container.read(progressProvider.notifier).forget();
    expect(
      container.read(progressProvider).toJson(),
      const StudyProgress().toJson(),
    );
  });
}
