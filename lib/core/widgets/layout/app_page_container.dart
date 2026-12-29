import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';

/// Semantic horizontal width presets for top-level page bodies.
enum AppPageWidth {
  /// Narrow centered auth/onboarding card (`420 dp`).
  login(AppDimensions.maxLoginWidth),

  /// Comfortable single-column reading/form width (`720 dp`).
  reading(AppDimensions.maxFormWidth),

  /// Balanced 2-pane key-value workspace & desktop form width (`1120 dp`).
  workspace(AppDimensions.maxWorkspaceWidth),

  /// Wide multi-column content width (`1280 dp`).
  wide(AppDimensions.maxContentWidth),

  /// Full expanded Bento / aligned-grid / supporting-pane canvas (`1440 dp`).
  expanded(AppDimensions.maxExpandedCanvasWidth),

  /// Edge-to-edge workspace (e.g. Two-Pane List-Detail).
  full(double.infinity);

  const AppPageWidth(this.maxWidth);

  final double maxWidth;
}

/// Centers [child] within a semantic [AppPageWidth] cap and optionally applies
/// the responsive [WindowLayout.pageMarginOf] horizontal inset.
class AppPageContainer extends StatelessWidget {
  const AppPageContainer({
    super.key,
    required this.child,
    this.width = AppPageWidth.wide,
    this.applyHorizontalPadding = false,
    this.topPadding = AppDimensions.paddingNone,
    this.bottomPadding = AppDimensions.paddingNone,
  });

  final Widget child;
  final AppPageWidth width;
  final bool applyHorizontalPadding;
  final double topPadding;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    Widget content = child;

    if (width != AppPageWidth.full) {
      content = Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width.maxWidth),
          child: content,
        ),
      );
    }

    if (applyHorizontalPadding || topPadding > 0 || bottomPadding > 0) {
      final horizontal = applyHorizontalPadding
          ? WindowLayout.pageMarginOf(context)
          : AppDimensions.paddingNone;
      content = Padding(
        padding: EdgeInsets.fromLTRB(
          horizontal,
          topPadding,
          horizontal,
          bottomPadding,
        ),
        child: content,
      );
    }

    return content;
  }
}
