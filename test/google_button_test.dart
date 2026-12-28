import 'package:edtug/widgets/google_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(WidgetTester tester, VoidCallback? onTap) =>
      tester.pumpWidget(
        MaterialApp(home: Center(child: GoogleButton(onTap: onTap))),
      );

  testWidgets('tapping it calls onTap', (tester) async {
    var taps = 0;
    await show(tester, () => taps++);
    await tester.tap(find.byType(GoogleButton));
    expect(taps, 1);
    expect(find.bySemanticsLabel('Sign in with Google'), findsOneWidget);
  });

  testWidgets('disabled: it takes no taps', (tester) async {
    await show(tester, null);
    expect(tester.widget<InkWell>(find.byType(InkWell)).onTap, isNull);
  });

  testWidgets("keeps Google's proportions", (tester) async {
    await show(tester, () {});
    final size = tester.getSize(find.byType(GoogleButton));
    expect(size.width / size.height, 180 / 40);
  });
}
