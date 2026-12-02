import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:market_food/core/splash_policy.dart';
import 'package:market_food/features/splash/ui/splash_screen.dart';

/// The full animation is covered by the app's own start-up test. This covers the other
/// nine-tenths of launches: the ones that must not sit through it.
void main() {
  testWidgets('a brief start shows the mark and is gone in under a second', (
    tester,
  ) async {
    var finished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(
          mode: SplashMode.brief,
          onFinished: () => finished = true,
        ),
      ),
    );

    // The mark is there at once - no decoding, no waiting on a player.
    expect(find.byType(Image), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    expect(finished, isFalse, reason: 'it should still be showing the mark');

    await tester.pump(SplashScreen.briefDuration);
    expect(finished, isTrue, reason: 'it must hand over without being asked twice');
    expect(
      SplashScreen.briefDuration,
      lessThan(const Duration(seconds: 1)),
      reason: 'a daily customer pays this on every single start',
    );
  });
}
