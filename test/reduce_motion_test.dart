import 'package:edtug/game/tug_game.dart';
import 'package:edtug/theme/app_motion.dart';
import 'package:edtug/theme/app_theme.dart';
import 'package:edtug/widgets/answer_widgets.dart';
import 'package:edtug/widgets/match_widgets.dart';
import 'package:edtug/widgets/result_layout.dart';
import 'package:edtug/widgets/rope_meter.dart';
import 'package:edtug/widgets/tugsy_rive.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The match and game over always animate, whatever "Reduce motion" says.
/// Tugsy flying between menu pages does stop.
void main() {
  Widget app(Widget child, {required bool reduced}) => MaterialApp(
    theme: AppTheme.light,
    builder: (context, page) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: page!,
    ),
    home: Scaffold(body: Center(child: child)),
  );

  for (final reduced in [true, false]) {
    final still = 'Reduce motion ${reduced ? 'on' : 'off'}';

    for (final state in [OptionState.wrong, OptionState.reveal]) {
      testWidgets('answer ${state.name}: $still', (tester) async {
        Widget row(OptionState s) => app(
          OptionRow(letter: 'A', label: 'Lagos', state: s),
          reduced: reduced,
        );
        await tester.pumpWidget(row(state));
        final before = tester.getRect(find.text('Lagos'));
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.getRect(find.text('Lagos')), isNot(before));
      });
    }

    testWidgets('rope marker: $still', (tester) async {
      Widget meter(int lead) => app(RopeMeter(lead: lead), reduced: reduced);
      double left() => tester
          .getTopLeft(
            find.descendant(
              of: find.byType(AnimatedPositioned),
              matching: find.byType(Container),
            ),
          )
          .dx;
      await tester.pumpWidget(meter(0));
      final start = left();
      await tester.pumpWidget(meter(2));
      await tester.pump(const Duration(milliseconds: 16));
      final soon = left();
      await tester.pumpAndSettle();
      expect(left(), lessThan(start)); // it gets there either way
      expect(soon, isNot(left()));
    });

    testWidgets('countdown: $still', (tester) async {
      Widget count(int n) => app(
        Stack(
          children: [CountdownOverlay(value: n, hint: '')],
        ),
        reduced: reduced,
      );
      await tester.pumpWidget(count(3));
      await tester.pumpWidget(count(2));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsOneWidget); // still fading out
    });

    testWidgets('game over: $still', (tester) async {
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      bool? tugsyStill;
      const side = ResultSide(
        avatar: Text('🦊'),
        avatarColor: Colors.white,
        name: 'Sam',
        score: 8,
      );
      await tester.pumpWidget(
        app(
          ResultLayout(
            kind: ResultKind.won,
            title: 'You won!',
            subtitle: '',
            left: side,
            right: side,
            leftWon: true,
            statCards: const [],
            onHome: () {},
            // Stands where Tugsy does and asks what he would ask.
            hero: Builder(
              builder: (context) {
                tugsyStill = AppMotion.reduced(context);
                return const SizedBox(width: 10, height: 10);
              },
            ),
          ),
          reduced: reduced,
        ),
      );
      await tester.pump();
      expect(tugsyStill, isFalse);
      expect(find.text('8'), findsNothing); // the scores count up from 0
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('8'), findsNWidgets(2));
      expect(tester.hasRunningAnimations, isTrue); // the sunburst turns
    });

    testWidgets('Tugsy between pages: $still', (tester) async {
      const box = SizedBox(width: 40, height: 40);
      await tester.pumpWidget(
        app(
          const TugsyHero(tag: 't', child: box),
          reduced: reduced,
        ),
      );
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Align(
            alignment: Alignment.topLeft,
            child: TugsyHero(tag: 't', child: Text('there')),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getTopLeft(find.text('there')) == Offset.zero, reduced);
    });

    testWidgets('the rope: $still, and still follows the score', (
      tester,
    ) async {
      final game = TugGame();
      Future<void> run(int frames) async {
        for (var i = 0; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      await tester.pumpWidget(app(GameWidget(game: game), reduced: reduced));
      await run(5);
      final start = game.hands.value.left.dx;
      expect(start, greaterThan(0)); // the game is really running
      game.setLead(3);
      await run(2);
      final soon = game.hands.value.left.dx;
      await run(400);
      final end = game.hands.value.left.dx;
      expect(end, lessThan(start - 10));
      expect((soon - end).abs(), greaterThan(0.5));
    });
  }
}
