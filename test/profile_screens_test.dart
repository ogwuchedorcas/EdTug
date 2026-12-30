import 'package:edtug/core/models/player_profile.dart';
import 'package:edtug/data/account_server_client.dart';
import 'package:edtug/data/firestore_quota_store.dart';
import 'package:edtug/providers/account_provider.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/providers/progress_provider.dart';
import 'package:edtug/providers/quota_provider.dart';
import 'package:edtug/providers/settings_provider.dart';
import 'package:edtug/screens/account_screen.dart';
import 'package:edtug/screens/help_screen.dart';
import 'package:edtug/screens/player_setup_screen.dart';
import 'package:edtug/screens/profile_screen.dart';
import 'package:edtug/theme/app_theme.dart';
import 'package:edtug/widgets/google_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sign_in_fakes.dart';

class FakeQuota implements FirestoreQuotaStore {
  final int used;
  FakeQuota(this.used);

  @override
  Stream<int> watchUsed(String uid, String month) => Stream.value(used);
}

void main() {
  late ProviderContainer container;
  late FakeAuthService auth;
  var played = 0;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    String uid = 'google-uid',
    int used = 1,
    bool hasPlayed = true,
    Size size = const Size(440, 956),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    auth = FakeAuthService(uid);
    played = 0;
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        profileUploaderProvider.overrideWithValue(FakeCloud()),
        progressStoreProvider.overrideWithValue(FakeProgressStore()),
        authServiceProvider.overrideWithValue(auth),
        quotaStoreProvider.overrideWithValue(FakeQuota(used)),
        accountServerProvider.overrideWith(
          (ref) => AccountServerClient(
            address: Uri.parse('https://example.com/'),
            auth: auth,
            newClient: () => MockClient((_) async => http.Response('{}', 500)),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(profileProvider.notifier).save(player('Sam'));
    if (hasPlayed) container.read(progressProvider.notifier).matchFinished();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: ProfileScreen(onPlay: () => played++),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  testWidgets('signed in: email, stats and quizzes left', (tester) async {
    await open(tester);
    expect(find.text('Sam'), findsOneWidget);
    expect(find.text('Age 17+'), findsOneWidget);
    expect(find.textContaining('sam@example.com'), findsOneWidget);
    expect(find.text('1 day'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('2 of 3 AI quizzes left this month'), findsOneWidget);
  });

  testWidgets('signed in, all quizzes used', (tester) async {
    await open(tester, used: 3);
    expect(
      find.text('You\'ve used all 3 AI quizzes this month'),
      findsOneWidget,
    );
    expect(find.text('Upgrade for more'), findsOneWidget);
  });

  testWidgets('signed in, never played: Start a tug', (tester) async {
    await open(tester, hasPlayed: false);
    await tap(tester, find.text('Start a tug'));
    expect(played, 1);
  });

  testWidgets('a guest is asked to sign in, and signing in works', (
    tester,
  ) async {
    await open(tester, uid: 'guest');
    expect(find.text('Not signed in'), findsOneWidget);
    expect(find.textContaining('sam@example.com'), findsNothing);
    await tap(tester, find.byType(GoogleButton));
    await tap(tester, find.text('Switch'));
    expect(find.textContaining('sam@example.com'), findsOneWidget);
    expect(find.text('Not signed in'), findsNothing);
  });

  testWidgets('Upgrade says coming soon', (tester) async {
    await open(tester);
    await tap(tester, find.text('Upgrade to Tug+'));
    expect(find.text('Tug+ is coming soon'), findsOneWidget);
    await tap(tester, find.text('Okay'));
    expect(find.text('Tug+ is coming soon'), findsNothing);
  });

  testWidgets('Edit changes the name, and starts from the old values', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Edit'));
    expect(find.text('Edit profile'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Zoe');
    await tap(tester, find.text('🦄')); // locked
    expect(find.text('Tug+ is coming soon'), findsOneWidget);
    await tap(tester, find.text('Okay'));
    await tap(tester, find.text('🐼'));
    await tap(tester, find.text('Save'));
    expect(find.byType(PlayerSetupScreen), findsNothing);
    expect(find.text('Zoe'), findsOneWidget);
    final saved = container.read(profileProvider).value!;
    expect(saved.avatarId, 'panda');
    expect(saved.ageBracket, AgeBracket.adults);
  });

  testWidgets('sound sheet switches are saved', (tester) async {
    await open(tester);
    await tap(tester, find.text('Sound & motion'));
    await tap(tester, find.text('Music'));
    await tap(tester, find.text('Reduce motion'));
    expect(container.read(settingsProvider).music, isFalse);
    expect(container.read(settingsProvider).reduceMotion, isTrue);
    expect(container.read(settingsProvider).soundEffects, isTrue);
    await tap(tester, find.text('Done'));
    expect(find.text('Music'), findsNothing);
  });

  testWidgets('sign out asks first; Cancel changes nothing', (tester) async {
    await open(tester);
    await tap(tester, find.text('Account'));
    await tap(tester, find.text('Sign out'));
    expect(find.text('Sign out?'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    expect(auth.currentUid, 'google-uid');
    expect(find.byType(AccountScreen), findsOneWidget);
    await tap(tester, find.text('Sign out'));
    await tap(tester, find.text('Sign out').last);
    expect(auth.currentUid, isNot('google-uid'));
    expect(container.read(profileProvider).value, isNull);
  });

  testWidgets('a short title starts at the left edge', (tester) async {
    await open(tester);
    await tap(tester, find.text('Account'));
    expect(tester.getTopLeft(find.text('Account').last).dx, 24);
  });

  testWidgets('a failed deletion says so and keeps the account', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Account'));
    await tap(tester, find.text('Delete account'));
    await tap(tester, find.text('Delete my account'));
    expect(find.text('Your account was not deleted'), findsOneWidget);
    expect(container.read(profileProvider).value!.nickname, 'Sam');
    await tap(tester, find.text('Keep my account'));
    expect(find.byType(AccountScreen), findsOneWidget);
  });

  // A too-wide or too-tall layout fails these by itself.
  for (final (name, size, scale) in [
    ('a small phone with large text', const Size(320, 568), 1.3),
    ('a tablet', const Size(800, 1280), 1.0),
  ]) {
    for (final uid in ['google-uid', 'guest']) {
      testWidgets('every page fits $name ($uid)', (tester) async {
        await open(tester, uid: uid, size: size, textScale: scale);
        await tap(tester, find.text('Edit'));
        await tester.binding.handlePopRoute();
        await settle(tester);
        await tap(tester, find.text('Sound & motion'));
        await tap(tester, find.text('Done'));
        await tap(tester, find.text('Help & about'));
        expect(find.byType(HelpScreen), findsOneWidget);
        await tester.binding.handlePopRoute();
        await settle(tester);
        await tap(tester, find.text('Account'));
        expect(find.byType(AccountScreen), findsOneWidget);
        if (uid == 'google-uid') {
          await tap(tester, find.text('Delete account'));
          expect(find.text('Keep my account'), findsOneWidget);
        }
      });
    }
    testWidgets('never played fits $name', (tester) async {
      await open(tester, hasPlayed: false, size: size, textScale: scale);
      expect(find.text('No matches yet'), findsOneWidget);
    });
  }
}
