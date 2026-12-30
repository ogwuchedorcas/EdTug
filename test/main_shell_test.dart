import 'package:edtug/core/models/subject.dart';
import 'package:edtug/data/firestore_quota_store.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/providers/progress_provider.dart';
import 'package:edtug/providers/quiz_providers.dart';
import 'package:edtug/providers/quota_provider.dart';
import 'package:edtug/screens/home_screen.dart';
import 'package:edtug/screens/main_shell.dart';
import 'package:edtug/screens/profile_screen.dart';
import 'package:edtug/screens/subjects_screen.dart';
import 'package:edtug/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sign_in_fakes.dart';

class _Quota implements FirestoreQuotaStore {
  @override
  Stream<int> watchUsed(String uid, String month) => Stream.value(0);
}

void main() {
  const width = 440.0;

  Future<void> open(WidgetTester tester, {bool reduced = false}) async {
    tester.view.physicalSize = const Size(width, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        profileUploaderProvider.overrideWithValue(FakeCloud()),
        progressStoreProvider.overrideWithValue(FakeProgressStore()),
        authServiceProvider.overrideWithValue(FakeAuthService('google-uid')),
        quotaStoreProvider.overrideWithValue(_Quota()),
        subjectsProvider.overrideWith((ref) async => <Subject>[]),
        setsProvider.overrideWith((ref) async => []),
      ],
    );
    addTearDown(container.dispose);
    await container.read(profileProvider.notifier).save(player('Sam'));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: const MainShell(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
  }

  double? left(WidgetTester tester, Type screen) {
    final found = find.byType(screen); // skips hidden tabs
    return found.evaluate().isEmpty ? null : tester.getTopLeft(found).dx;
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await tester.pump();
  }

  testWidgets('a tab to the right slides in from the right', (tester) async {
    await open(tester);
    expect(left(tester, HomeScreen), 0);
    expect(left(tester, ProfileScreen), isNull);

    await tapTab(tester, 'Profile');
    expect(left(tester, ProfileScreen), width);
    await tester.pump(const Duration(milliseconds: 100));
    expect(left(tester, ProfileScreen), inExclusiveRange(0, width));
    expect(left(tester, HomeScreen), inExclusiveRange(-width / 3, 0));
    expect(left(tester, SubjectsScreen), isNull); // not flown past

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(left(tester, ProfileScreen), 0);
    expect(left(tester, HomeScreen), isNull);
  });

  testWidgets('a tab to the left comes back from the left', (tester) async {
    await open(tester);
    await tapTab(tester, 'Study');
    await tester.pump(const Duration(milliseconds: 500));
    await tapTab(tester, 'Home');
    await tester.pump(const Duration(milliseconds: 100));
    expect(left(tester, HomeScreen), inExclusiveRange(-width / 3, 0));
    expect(left(tester, SubjectsScreen), inExclusiveRange(0, width));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(left(tester, HomeScreen), 0);
    expect(left(tester, SubjectsScreen), isNull);
  });

  testWidgets('tapping quickly ends on the last tab', (tester) async {
    await open(tester);
    await tapTab(tester, 'Profile');
    await tester.pump(const Duration(milliseconds: 50));
    await tapTab(tester, 'Study');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(left(tester, SubjectsScreen), 0);
    expect(left(tester, ProfileScreen), isNull);
    expect(left(tester, HomeScreen), isNull);
  });

  testWidgets('with Reduce motion the tab just appears', (tester) async {
    await open(tester, reduced: true);
    await tapTab(tester, 'Profile');
    expect(left(tester, ProfileScreen), 0);
    expect(left(tester, HomeScreen), isNull);
  });
}
