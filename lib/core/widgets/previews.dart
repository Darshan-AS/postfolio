import 'package:flutter/widget_previews.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/domain/investment_projection_card.dart';
import 'package:postfolio/core/widgets/expressive/app_button.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_theme.dart';
import 'package:postfolio/core/widgets/expressive/app_loading_indicator.dart';

/// Shared theme configuration for Postfolio widget previews.
final class PostfolioPreviewTheme extends PreviewThemeData {
  const PostfolioPreviewTheme({required this.brightness});

  final Brightness brightness;

  @override
  Widget apply(BuildContext context, Widget child) {
    return Theme(
      data: brightness == Brightness.dark
          ? AppTheme.darkTheme
          : AppTheme.lightTheme,
      child: Builder(builder: (context) => AppExpressiveTheme(child: child)),
    );
  }
}

PreviewThemeData postfolioLightPreviewTheme() =>
    const PostfolioPreviewTheme(brightness: Brightness.light);

PreviewThemeData postfolioDarkPreviewTheme() =>
    const PostfolioPreviewTheme(brightness: Brightness.dark);

/// Standard multi-configuration preview matrix (Light, Dark, and 1.5x text scale).
final class PostfolioPreview extends MultiPreview {
  const PostfolioPreview({this.name, this.group, this.size});

  final String? name;
  final String? group;
  final Size? size;

  @override
  List<Preview> get previews => [
    Preview(
      name: name == null ? 'Light' : '$name (Light)',
      group: group ?? 'Default',
      size: size,
      brightness: Brightness.light,
      theme: postfolioLightPreviewTheme,
    ),
    Preview(
      name: name == null ? 'Dark' : '$name (Dark)',
      group: group ?? 'Default',
      size: size,
      brightness: Brightness.dark,
      theme: postfolioDarkPreviewTheme,
    ),
    Preview(
      name: name == null ? 'Large Text 1.5x' : '$name (1.5x)',
      group: group ?? 'Default',
      size: size,
      brightness: Brightness.light,
      textScaleFactor: 1.5,
      theme: postfolioLightPreviewTheme,
    ),
  ];
}

@PostfolioPreview(
  name: 'AppButton Variants',
  group: 'Design System',
  size: Size(360, 280),
)
Widget previewAppButtons() {
  return Padding(
    padding: const EdgeInsets.all(AppDimensions.paddingMd),
    child: Wrap(
      spacing: AppDimensions.paddingSm,
      runSpacing: AppDimensions.paddingSm,
      children: [
        AppButton(
          label: 'Collect',
          variant: AppButtonVariant.filled,
          onPressed: () {},
        ),
        AppButton(
          label: 'Deposit',
          variant: AppButtonVariant.tonal,
          onPressed: () {},
        ),
        AppButton(
          label: 'Cancel',
          variant: AppButtonVariant.outlined,
          onPressed: () {},
        ),
        AppButton.toggle(
          label: 'Selected',
          icon: HugeIcons.strokeRoundedTick01,
          selected: true,
          onPressed: () {},
        ),
        AppButton.toggle(label: 'Off', selected: false, onPressed: () {}),
        AppButton(
          label: 'Saving',
          isLoading: true,
          isDestructive: true,
          onPressed: () {},
        ),
        const AppButton(
          label: 'Delete',
          icon: HugeIcons.strokeRoundedDelete02,
          isDestructive: true,
          onPressed: null,
        ),
      ],
    ),
  );
}

@PostfolioPreview(
  name: 'Indicators & Progress',
  group: 'Design System',
  size: Size(360, 200),
)
Widget previewAppIndicators() {
  return Builder(
    builder: (context) => Padding(
      padding: const EdgeInsets.all(AppDimensions.paddingLg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              AppLoadingIndicator(),
              AppLoadingIndicator(contained: true),
            ],
          ),
          AppSpacings.gapLg,
          const AppLinearProgress(value: 0.65),
          AppSpacings.gapMd,
          AppLinearProgress(
            value: 0.35,
            color: AppFinancialColors.of(context).settled.accent,
          ),
        ],
      ),
    ),
  );
}

@PostfolioPreview(
  name: 'InvestmentProjectionCard',
  group: 'Domain',
  size: Size(360, 320),
)
Widget previewInvestmentProjectionCard() {
  return Padding(
    padding: const EdgeInsets.all(AppDimensions.paddingMd),
    child: InvestmentProjectionCard(
      projection: InvestmentProjection.wealthAccumulation(
        totalInvested: 60000,
        maturityAmount: 71366,
        totalInterestEarned: 11366,
        maturityDate: DateTime(2031, 4, 20),
        interestRate: 6.7,
        termYears: 5,
      ),
    ),
  );
}
