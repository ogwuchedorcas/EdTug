import 'dart:async';

import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sign_in_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeCloud cloud;
  late FakeAuthService auth;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    cloud = FakeCloud();
    auth = FakeAuthService('guest');
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        profileUploaderProvider.overrideWithValue(cloud),
        authServiceProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(container.dispose);
    await container.read(profileProvider.future);
  });

  ProfileNotifier notifier() => container.read(profileProvider.notifier);
  String? onPhone() => container.read(profileProvider).value?.nickname;

  test('a new guest profile is uploaded', () async {
    await notifier().save(player('Guest'));
    await notifier().syncWith('guest');
    expect(cloud.docs['guest']!.nickname, 'Guest');
  });

  test('same account: a change on the phone is uploaded', () async {
    await notifier().save(player('Old'));
    await notifier().syncWith('guest');
    await notifier().save(player('New'));
    await notifier().syncWith('guest');
    expect(cloud.docs['guest']!.nickname, 'New');
  });

  test('same account, nothing changed: no upload', () async {
    await notifier().save(player('Guest'));
    await notifier().syncWith('guest');
    await notifier().syncWith('guest');
    expect(cloud.uploads, ['guest']);
  });

  test('unsent guest profile never overwrites the Google one', () async {
    cloud.docs['google-uid'] = player('Returning');
    await notifier().save(player('Guest')); // never synced
    auth.currentUid = 'google-uid';
    // The path the app takes by itself when the uid changes.
    // main.dart listens to it for as long as the app runs, so do the same.
    container.listen(profileSyncProvider, (_, _) {});
    await container.read(profileSyncProvider.future);
    await pumpEventQueue();
    expect(container.read(profileSyncProvider).isLoading, isFalse);
    expect(cloud.docs['google-uid']!.nickname, 'Returning');
    expect(cloud.uploads, isEmpty);
    expect(onPhone(), 'Returning');
  });

  test('Google account with no profile gets the one on the phone', () async {
    await notifier().save(player('Guest'));
    auth.currentUid = 'google-uid';
    await notifier().syncWith('google-uid');
    expect(cloud.docs['google-uid']!.nickname, 'Guest');
    expect(onPhone(), 'Guest');
  });

  test('download fails: nothing lost, and the next try restores', () async {
    cloud.docs['google-uid'] = player('Returning');
    await notifier().save(player('Guest'));
    auth.currentUid = 'google-uid';
    cloud.offline = true;
    await expectLater(notifier().syncWith('google-uid'), throwsStateError);
    expect(onPhone(), 'Guest');

    cloud.offline = false;
    await notifier().syncWith('google-uid');
    expect(onPhone(), 'Returning');
    expect(cloud.uploads, isEmpty);
  });

  test('a slow download for the old account is ignored', () async {
    cloud.docs['guest'] = player('Old guest');
    cloud.docs['google-uid'] = player('Returning');
    final gate = cloud.gate = Completer<void>();
    final slow = notifier().syncWith('guest');
    await pumpEventQueue(); // it is now waiting for the guest's profile

    cloud.gate = null;
    auth.currentUid = 'google-uid';
    await notifier().syncWith('google-uid');
    gate.complete();
    await slow;
    expect(onPhone(), 'Returning');
  });
}
