import 'package:flutter/widgets.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';

/// Dynamic bottom breathing room for vertical scrollables so content glides
/// cleanly beneath the system gesture bar instead of clipping at a hard
/// [SafeArea] boundary, while ensuring the last row clears the bar completely.
class AppBottomPadding extends StatelessWidget {
  const AppBottomPadding({super.key, this.minimum = AppDimensions.paddingLg});

  final double minimum;

  /// Returns the bottom system navigation inset plus [minimum] breathing room.
  static double of(
    BuildContext context, {
    double minimum = AppDimensions.paddingLg,
  }) {
    final viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    return viewPadding + minimum;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: of(context, minimum: minimum));
  }
}
