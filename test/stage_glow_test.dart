import 'package:edtug/core/models/ai_profile.dart';
import 'package:edtug/core/models/match_config.dart';
import 'package:edtug/core/models/question.dart';
import 'package:edtug/game/tug_stage.dart';
import 'package:edtug/providers/match_provider.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/providers/progress_provider.dart';
import 'package:edtug/screens/match_screen.dart';
import 'package:edtug/theme/app_theme.dart';
import 'package:edtug/widgets/stage_glow.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sign_in_fakes.dart';

void main() {
  Future<ProviderContainer> open(
    WidgetTester tester,
    Size size, {
    AiProfile? opponent,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    // A camera notch, which pushes the scene off the screen's middle.
    tester.view.padding = size.width > size.height
        ? const FakeViewPadding(left: 40)
        : const FakeViewPadding(top: 40);
    addTearDown(tester.view.reset);
    // The app's own font: the test one is much wider and would overflow.
    final font = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-VariableFont_wght.ttf'));
    await tester.runAsync(font.load);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        progressStoreProvider.overrideWithValue(FakeProgressStore()),
      ],
    );
    await container
        .read(matchProvider.notifier)
        .startMatch(
          MatchConfig(
            topicId: 't',
            duration: const Duration(minutes: 2),
            opponent: opponent,
            questions: [
              MultipleChoiceQuestion(
                id: 'q',
                subject: 'math',
                topic: 't',
                questionText: '7 + 5?',
                options: const ['12', '13', '11', '10'],
                correctIndex: 0,
              ),
            ],
          ),
        );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const MatchScreen(),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1)); // past 3-2-1-Go
    }
    return container;
  }

  void expectCentred(WidgetTester tester, double shorterSide) {
    final rope = tester.getCenter(find.byType(TugStage));
    var rings = paints;
    for (final width in [1.5, 1.15, 0.8]) {
      rings = rings
        ..circle(x: rope.dx, y: rope.dy, radius: shorterSide * width / 2);
    }
    expect(find.byType(StageGlow), rings);
  }

  Future<void> close(WidgetTester tester, ProviderContainer c) async {
    await tester.pumpWidget(const SizedBox());
    c.read(matchProvider.notifier).clearMatch();
    c.dispose();
  }

  for (final size in const [Size(956, 440), Size(640, 360), Size(1280, 800)]) {
    testWidgets('two players, $size', (tester) async {
      final c = await open(tester, size);
      expectCentred(tester, size.height);
      await close(tester, c);
    });
  }

  for (final size in const [Size(440, 956), Size(360, 700), Size(800, 1280)]) {
    testWidgets('vs Tugsy, $size, then turned sideways', (tester) async {
      final c = await open(tester, size, opponent: AiProfile.professor);
      expectCentred(tester, size.width);
      tester.view.physicalSize = size.flipped;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expectCentred(tester, size.width);
      await close(tester, c);
    });
  }
}
