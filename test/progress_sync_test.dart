import 'dart:async';

import 'package:edtug/core/models/study_progress.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/providers/progress_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sign_in_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late FakeProgressStore store;
  late FakeAuthService auth;
  late ProviderContainer container;

  /// Starts the app again with whatever is saved on the phone.
  void startApp() {
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        progressStoreProvider.overrideWithValue(store),
        authServiceProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(container.dispose);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = FakeProgressStore();
    auth = FakeAuthService('guest');
    startApp();
  });

  ProgressNotifier notifier() => container.read(progressProvider.notifier);
  StudyProgress onPhone() => container.read(progressProvider);

  test('a finished match is uploaded', () async {
    notifier().matchFinished();
    await notifier().syncWith('guest');
    expect(store.docs['guest']!.goalDone, 1);
  });

  test('nothing played yet: nothing is uploaded', () async {
    await notifier().syncWith('guest');
    expect(store.uploads, isEmpty);
  });

  test('switch: the account progress wins over the guest one', () async {
    store.docs['google-uid'] = const StudyProgress(streak: 9);
    notifier().matchFinished(); // unsent guest progress
    auth.currentUid = 'google-uid';
    await notifier().syncWith('google-uid');
    expect(onPhone().streak, 9);
    expect(store.docs['google-uid']!.streak, 9);
    expect(store.uploads, isEmpty);
  });

  test('switch: an account with none gets the guest progress', () async {
    notifier().matchFinished();
    await notifier().syncWith('guest');
    auth.currentUid = 'google-uid';
    await notifier().syncWith('google-uid');
    expect(store.docs['google-uid']!.goalDone, 1);
    expect(onPhone().goalDone, 1);
  });

  test('switch while offline: the account progress still wins later', () async {
    store.docs['google-uid'] = const StudyProgress(streak: 9);
    notifier().matchFinished();
    auth.currentUid = 'google-uid';
    store.offline = true;
    await expectLater(notifier().syncWith('google-uid'), throwsStateError);
    expect(onPhone().goalDone, 1); // nothing lost on the phone
    notifier().matchFinished();

    store.offline = false;
    startApp();
    await notifier().syncWith('google-uid');
    expect(onPhone().streak, 9);
    expect(store.uploads, isEmpty);
  });

  test('next app start picks up progress from another phone', () async {
    notifier().matchFinished();
    await notifier().syncWith('guest');
    store.docs['guest'] = const StudyProgress(streak: 5, goalDone: 2);
    startApp();
    await notifier().syncWith('guest');
    expect(onPhone().streak, 5);
    expect(prefs.getString('study_progress_v1'), contains('"streak":5'));
  });

  test('next app start sends progress made offline', () async {
    notifier().matchFinished();
    await notifier().syncWith('guest');
    store.offline = true;
    notifier().matchFinished();
    await expectLater(notifier().syncWith('guest'), throwsStateError);
    store.offline = false;
    startApp();
    await notifier().syncWith('guest');
    expect(store.docs['guest']!.goalDone, 2);
  });

  test('a match finished during the download is not lost', () async {
    notifier().matchFinished();
    await notifier().syncWith('guest');
    startApp();
    final gate = store.fetchGate = Completer<void>();
    final slow = notifier().syncWith('guest');
    await pumpEventQueue();
    notifier().matchFinished();
    gate.complete();
    await slow;
    expect(onPhone().goalDone, 2);
    expect(store.docs['guest']!.goalDone, 2);
  });

  test('a match finished during the upload is sent next', () async {
    notifier().matchFinished();
    final gate = store.uploadGate = Completer<void>();
    final slow = notifier().syncWith('guest');
    await pumpEventQueue();
    notifier().matchFinished();
    store.uploadGate = null;
    gate.complete();
    await slow;
    await notifier().syncWith('guest');
    expect(store.docs['guest']!.goalDone, 2);
  });

  test('the running app syncs by itself, then goes quiet', () async {
    container.listen(progressSyncProvider, (_, _) {});
    await pumpEventQueue();
    notifier().matchFinished();
    await pumpEventQueue();
    expect(store.docs['guest']!.goalDone, 1);
    await pumpEventQueue();
    expect(store.uploads, ['guest']);
    expect(container.read(progressSyncProvider).isLoading, isFalse);
  });
}
