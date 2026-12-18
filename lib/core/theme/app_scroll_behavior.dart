import 'package:material_ui/material_ui.dart';

/// App-wide scroll behavior that attaches a [Scrollbar] to every vertical
/// scrollable so long account/customer lists always show scroll position,
/// while omitting scrollbars on horizontal strips.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (axisDirectionToAxis(details.direction) == Axis.horizontal) {
      return child;
    }

    return Scrollbar(
      controller: details.controller,
      interactive: true,
      child: child,
    );
  }
}
