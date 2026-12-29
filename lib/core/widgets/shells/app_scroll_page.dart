import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/expressive/app_refresh_indicator.dart';
import 'package:postfolio/core/widgets/layout/app_bottom_padding.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';

/// Canonical single-column scrollable page shell.
///
/// Centralizes responsive horizontal [WindowLayout.pageMarginOf], optional
/// [SafeArea], optional [AppRefreshIndicator], bottom inset padding, and
/// [AppPageContainer] max-width framing so feature screens do not repeat scroll
/// and margin boilerplate or subscribe to [WindowLayout] directly.
class AppScrollPage extends StatelessWidget {
  const AppScrollPage({
    super.key,
    required this.child,
    this.width = AppPageWidth.reading,
    this.controller,
    this.onRefresh,
    this.topPadding = AppDimensions.paddingSm,
    this.bottomPadding,
    this.bottomPaddingMinimum = AppDimensions.paddingXl,
    this.safeArea = true,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
  });

  final Widget child;
  final AppPageWidth width;
  final ScrollController? controller;
  final Future<void> Function()? onRefresh;
  final double topPadding;
  final double? bottomPadding;
  final double bottomPaddingMinimum;
  final bool safeArea;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  @override
  Widget build(BuildContext context) {
    final pageMargin = WindowLayout.pageMarginOf(context);
    final resolvedBottom =
        bottomPadding ??
        AppBottomPadding.of(context, minimum: bottomPaddingMinimum);

    Widget scroll = SingleChildScrollView(
      controller: controller,
      keyboardDismissBehavior: keyboardDismissBehavior,
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        pageMargin,
        topPadding,
        pageMargin,
        resolvedBottom,
      ),
      child: AppPageContainer(width: width, child: child),
    );

    if (onRefresh != null) {
      scroll = AppRefreshIndicator(onRefresh: onRefresh!, child: scroll);
    }

    if (safeArea) {
      scroll = SafeArea(bottom: false, child: scroll);
    }

    return scroll;
  }
}
