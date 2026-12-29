import 'dart:async';

import 'package:edtug/core/models/study_progress.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/providers/progress_provider.dart';
import 'package:edtug/screens/onboarding_flow.dart';
import 'package:edtug/screens/player_setup_screen.dart';
import 'package:edtug/screens/sign_in_screen.dart';
import 'package:edtug/screens/welcome_screen.dart';
import 'package:edtug/widgets/google_sign_in_flow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sign_in_fakes.dart';

void main() {
  late FakeCloud cloud;
  late FakeProgressStore progress;
  late FakeAuthService auth;
  late ProviderContainer container;

  // The mascot animates for ever, so pumpAndSettle would never finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openSignIn(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    cloud = FakeCloud();
    progress = FakeProgressStore();
    auth = FakeAuthService('guest');
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        profileUploaderProvider.overrideWithValue(cloud),
        progressStoreProvider.overrideWithValue(progress),
        authServiceProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: OnboardingFlow()),
      ),
    );
    await settle(tester);
    tester.widget<WelcomeScreen>(find.byType(WelcomeScreen)).onCreateAccount();
    await settle(tester);
  }

  Future<void> openAndTapGoogle(WidgetTester tester) async {
    await openSignIn(tester);
    tester.widget<SignInScreen>(find.byType(SignInScreen)).onGoogle!();
    await settle(tester);
    expect(find.text('Switch accounts?'), findsOneWidget);
    expect(auth.currentUid, 'guest'); // nothing happens before the answer
  }

  testWidgets('while Google is working, Skip and back do nothing', (
    tester,
  ) async {
    await openSignIn(tester);
    final gate = auth.gate = Completer<void>();
    tester.widget<SignInScreen>(find.byType(SignInScreen)).onGoogle!();
    await tester.pump(); // blocked from the very next frame
    await tester.tap(find.text('Skip for now'), warnIfMissed: false);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(PlayerSetupScreen), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    gate.complete();
    await settle(tester);
    expect(find.text('Switch accounts?'), findsOneWidget);
  });

  testWidgets('once it has finished, Skip works again', (tester) async {
    await openAndTapGoogle(tester);
    await tester.tap(find.text('Not now'));
    await settle(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('Skip for now'));
    await settle(tester);
    expect(find.byType(PlayerSetupScreen), findsOneWidget);
  });

  testWidgets('switch accepted: the profile comes back', (tester) async {
    await openAndTapGoogle(tester);
    cloud.docs['google-uid'] = player('Returning');
    progress.docs['google-uid'] = const StudyProgress(streak: 9);
    await tester.tap(find.text('Switch'));
    await settle(tester);
    expect(auth.currentUid, 'google-uid');
    expect(container.read(profileProvider).value?.nickname, 'Returning');
    expect(container.read(progressProvider).streak, 9);
  });

  testWidgets('switch accepted, no saved profile: go to setup', (tester) async {
    await openAndTapGoogle(tester);
    await tester.tap(find.text('Switch'));
    await settle(tester);
    expect(find.byType(PlayerSetupScreen), findsOneWidget);
  });

  testWidgets('switch refused: still the guest on sign-in', (tester) async {
    await openAndTapGoogle(tester);
    await tester.tap(find.text('Not now'));
    await settle(tester);
    expect(auth.currentUid, 'guest');
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(container.read(profileProvider).value, isNull);
    expect(progress.fetches, 0);
  });

  testWidgets('profile download fails: says so, and can retry', (tester) async {
    await openAndTapGoogle(tester);
    cloud.offline = true;
    await tester.tap(find.text('Switch'));
    await settle(tester);
    expect(find.textContaining('could not load your profile'), findsOneWidget);
    expect(
      tester.widget<SignInScreen>(find.byType(SignInScreen)).onGoogle,
      isNotNull,
    );
  });

  testWidgets(
    'saved account is gone, new player: signs in without a question',
    (tester) async {
      await openSignIn(tester);
      auth.expired = true;
      cloud.docs['google-uid'] = player('Returning');
      tester.widget<SignInScreen>(find.byType(SignInScreen)).onGoogle!();
      await settle(tester);
      expect(find.text('Switch accounts?'), findsNothing);
      expect(auth.currentUid, 'google-uid');
      expect(container.read(profileProvider).value?.nickname, 'Returning');
    },
  );

  /// A player who already has a profile, on a screen with a Google button.
  Future<void> tapGoogleWithProfile(WidgetTester tester) async {
    await openSignIn(tester);
    auth.expired = true;
    await container.read(profileRepositoryProvider).save(player('Mine'));
    container.invalidate(profileProvider);
    await container.read(profileProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          key: UniqueKey(),
          home: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => continueWithGoogleFlow(context, ref),
              child: const Text('Google'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Google'));
    await settle(tester);
    expect(find.textContaining('has expired'), findsOneWidget);
  }

  testWidgets(
    'saved account is gone: my profile moves to a new Google account',
    (tester) async {
      await tapGoogleWithProfile(tester);
      await tester.tap(find.text('Switch'));
      await settle(tester);
      expect(container.read(profileProvider).value?.nickname, 'Mine');
      expect(cloud.docs['google-uid']?.nickname, 'Mine');
    },
  );

  testWidgets('saved account is gone, player says no: profile untouched', (
    tester,
  ) async {
    await tapGoogleWithProfile(tester);
    await tester.tap(find.text('Keep this one'));
    await settle(tester);
    expect(auth.currentUid, 'guest');
    expect(container.read(profileProvider).value?.nickname, 'Mine');
    expect(cloud.docs, isEmpty);
  });
}
