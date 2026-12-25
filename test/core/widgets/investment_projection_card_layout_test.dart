import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/domain/investment_projection_card.dart';
import 'package:postfolio/i18n/strings.g.dart';

void main() {
  final sampleProjection = InvestmentProjection.wealthAccumulation(
    totalInvested: 60000,
    maturityAmount: 71366,
    totalInterestEarned: 11366,
    maturityDate: DateTime(2031, 4, 20),
    interestRate: 6.7,
    termYears: 5,
  );

  Future<void> pumpCard(
    WidgetTester tester, {
    required Size windowSize,
    required double containerWidth,
  }) async {
    tester.view.physicalSize = windowSize * 2;
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: containerWidth,
              child: InvestmentProjectionCard(projection: sampleProjection),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'stacks total tile when constrained narrow even inside a wide desktop window',
    (tester) async {
      await pumpCard(
        tester,
        windowSize: const Size(1280, 800),
        containerWidth: 360,
      );

      final labelPos = tester.getTopLeft(
        find.text(t.projection.estimatedMaturity),
      );
      final amountPos = tester.getTopLeft(find.text('₹71,366'));

      expect(amountPos.dy, greaterThan(labelPos.dy));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('lays out total tile inline when parent gives >=600dp width', (
    tester,
  ) async {
    await pumpCard(
      tester,
      windowSize: const Size(1280, 800),
      containerWidth: 700,
    );

    final labelRect = tester.getRect(find.text(t.projection.estimatedMaturity));
    final amountRect = tester.getRect(find.text('₹71,366'));

    expect(amountRect.left, greaterThan(labelRect.right));
    expect(tester.takeException(), isNull);
  });
}
