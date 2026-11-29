import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_sheet.dart';
import 'package:stupid_simple_sheet/stupid_simple_sheet.dart';

/// Presents [builder] as a spring-physics modal bottom sheet on compact screens
/// and as a centred dialog on tablet/desktop widths, per the UI convention
/// "bottom sheets become dialogs on desktop".
///
/// Compact non-scrollable sheets use [AppExpressiveSheetRoute]; scrollable
/// sheets (`isScrollable: true`) use [StupidSimpleSheetRoute] for seamless
/// scroll-to-drag dismissal handoff. Both wrap their surface in a Material
/// [BottomSheet] (`enableDrag: false`) so [BottomSheetThemeData] and drag
/// handle styling remain consistent.
abstract final class AppAdaptiveSheet {
  static const double _dialogMaxWidth = 560.0;

  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < AppDimensions.breakpointTablet;

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool isDismissible = true,
    bool isScrollable = false,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (isCompact(context)) {
      final navigator = Navigator.of(context, rootNavigator: true);
      final localizations = MaterialLocalizations.of(context);
      final disableAnimations = MediaQuery.disableAnimationsOf(context);

      if (isScrollable) {
        return navigator.push<T>(
          StupidSimpleSheetRoute<T>(
            barrierDismissible: isDismissible,
            draggable: isDismissible,
            barrierLabel: localizations.scrimLabel,
            motion: disableAnimations
                ? const Motion.linear(Duration(milliseconds: 1))
                : const MaterialSpringMotion.expressiveSpatialDefault(),
            child: SafeArea(
              bottom: false,
              child: Builder(
                builder: (ctx) => Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(ctx).bottom,
                  ),
                  child: BottomSheet(
                    onClosing: () {},
                    enableDrag: false,
                    showDragHandle: true,
                    builder: builder,
                  ),
                ),
              ),
            ),
          ),
        );
      }

      return navigator.push<T>(
        AppExpressiveSheetRoute<T>(
          builder: builder,
          isDismissible: isDismissible,
          showDragHandle: true,
          barrierLabel: localizations.scrimLabel,
          barrierOnTapHint: localizations.scrimOnTapHint(
            localizations.bottomSheetLabel,
          ),
        ),
      );
    }

    return showDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      builder: (ctx) => Dialog(
        // Same surface as the bottom sheet, so the content looks the same in both
        // containers. On the default dialog surface a text field's tonal fill is the same
        // colour as the dialog and only its outline shows.
        backgroundColor: Theme.of(ctx).colorScheme.surfaceContainerLow,
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _dialogMaxWidth),
          child: builder(ctx),
        ),
      ),
    );
  }
}
