import 'package:flutter_test/flutter_test.dart';
import 'package:haptic_feedback/haptic_feedback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';

/// A saved action is felt as well as read.
void main() {
  tearDown(() {
    AppFeedback.clearAll();
    AppHaptics.resetForTest();
  });

  group('AppFeedback', () {
    testWidgets('a saved action is felt as well as read', (tester) async {
      final haptics = <HapticsType>[];
      AppHaptics.debugVibrateOverride = (type) async => haptics.add(type);

      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (inner) {
                context = inner;
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      AppFeedback.showResult(
        context,
        const Success<void, String>(null),
        successMessage: 'Saved',
      );
      await tester.pump();
      expect(find.text('Saved'), findsOneWidget);
      expect(haptics, [HapticsType.success]);

      // A failure is felt as an error, not a success.
      AppFeedback.showResult(
        context,
        const Failure<void, String>('No'),
        successMessage: 'Saved',
      );
      await tester.pump();
      expect(haptics, [HapticsType.success, HapticsType.error]);
    });
  });
}
