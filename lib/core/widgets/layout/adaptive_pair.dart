import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';

/// Container-query pair layout: places [left] and [right] side by side when the
/// parent container is at least [minPairWidth] wide and ambient text scale is
/// within [AppDimensions.largeTextScale]; otherwise stacks them into a [Column].
///
/// Using local [LayoutBuilder] constraints rather than screen width ensures
/// pairs embedded inside narrow split panes self-adapt automatically.
class AdaptivePair extends StatelessWidget {
  const AdaptivePair({
    super.key,
    required this.left,
    required this.right,
    this.minPairWidth = AppDimensions.minFormPairWidth,
    this.spacing = AppDimensions.paddingMd,
    this.stackedSpacing = AppDimensions.paddingLg,
    this.leftFlex = 1,
    this.rightFlex = 1,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.equalHeight = false,
  });

  final Widget left;
  final Widget right;
  final double minPairWidth;
  final double spacing;
  final double stackedSpacing;
  final int leftFlex;
  final int rightFlex;
  final CrossAxisAlignment crossAxisAlignment;

  /// When true, stretches both siblings to match the taller sibling while side
  /// by side. Only enable on static/short pairs, never inside scrolling lists.
  final bool equalHeight;

  @override
  Widget build(BuildContext context) {
    final largeText = AppDimensions.isLargeText(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stack = largeText || constraints.maxWidth < minPairWidth;
        if (stack) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              SizedBox(height: stackedSpacing),
              right,
            ],
          );
        }

        final row = Row(
          crossAxisAlignment: equalHeight
              ? CrossAxisAlignment.stretch
              : crossAxisAlignment,
          children: [
            Expanded(flex: leftFlex, child: left),
            SizedBox(width: spacing),
            Expanded(flex: rightFlex, child: right),
          ],
        );

        return equalHeight ? IntrinsicHeight(child: row) : row;
      },
    );
  }
}
