import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';

import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/widgets/expressive/app_menu.dart';
import 'package:postfolio/core/widgets/entity/entity_avatar.dart';
import 'package:postfolio/core/widgets/entity/entity_hero.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

export 'package:postfolio/core/widgets/expressive/app_group.dart'
    show AppGroupPosition;
export 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart'
    show AppAvatarShape;

class EntityAction {
  final String label;
  final Widget icon;

  final VoidCallback onTap;
  final bool isDestructive;
  final bool isInline;

  const EntityAction({
    required this.label,
    required this.icon,

    required this.onTap,
    this.isDestructive = false,
    this.isInline = false,
  });

  factory EntityAction.edit({
    required VoidCallback onTap,
    bool isInline = false,
  }) {
    return EntityAction(
      label: t.common.edit,
      icon: const AppIcon(
        HugeIcons.strokeRoundedEdit02,
        size: AppDimensions.iconMd,
      ),
      onTap: onTap,
      isInline: isInline,
    );
  }

  factory EntityAction.delete({required VoidCallback onTap}) {
    return EntityAction(
      label: t.common.delete,
      icon: const AppIcon(
        HugeIcons.strokeRoundedDelete02,
        size: AppDimensions.iconMd,
      ),
      onTap: onTap,
      isDestructive: true,
    );
  }
}

/// One row of an entity list: a shape avatar, a title with supporting content, an optional
/// trailing figure, inline actions and an overflow menu.
///
/// The row is a grouped tile: pass its [position] in the list so a run of rows reads as one
/// container. The page margin belongs to the list, not to the row, so the row's own right
/// edge is where the overflow button ends.
class EntityListTile extends StatelessWidget {
  final Widget? leading;
  final Widget? leadingIcon;
  final String? leadingText;
  final String? leadingSubtext;
  final Color? leadingBackgroundColor;
  final Color? leadingForegroundColor;

  /// Shape of the default leading avatar.
  final AppAvatarShape leadingShape;

  /// A status colour drawn as a stripe down the leading edge. It runs the row's full height
  /// and is cut by the row's own corners; a shorter bar with rounded ends was cut by them
  /// too, at an angle, and read as something stuck onto the card.
  final Color? indicatorColor;
  final String title;
  final Widget? subtitle;
  final Widget? trailing;

  /// Optional full-width block rendered below the main row (e.g. a primary action button).
  /// It shares the tile's tap surface and horizontal padding.
  final Widget? footer;

  /// Space between the main row and the [footer].
  final double footerSpacing;

  /// Optional override for the fraction of the row width [trailing] may occupy
  /// before truncating (defaults to `0.42` with action buttons, `0.48` without).
  final double? trailingMaxWidthFraction;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final List<EntityAction> actions;
  final bool isSelected;

  /// Where this row sits among its neighbours.
  final AppGroupPosition position;

  /// Identifies the entity the row stands for. With the same tag on the head of the
  /// entity's screen, the avatar and the title travel there when the row opens it (see
  /// [EntityHero]). A [subtitle] that should travel too wraps itself in an [EntityHero].
  final Object? heroTag;

  /// The part of the screen the [title] travels to. The screen's title, unless the row is
  /// titled by something that is a supporting line there.
  final EntityHeroPart titlePart;

  const EntityListTile({
    super.key,
    this.leading,
    this.leadingIcon,
    this.leadingText,
    this.leadingSubtext,
    this.leadingBackgroundColor,
    this.leadingForegroundColor,
    this.leadingShape = AppAvatarShape.cookie9,
    this.indicatorColor,
    required this.title,
    this.subtitle,
    this.trailing,
    this.footer,
    this.footerSpacing = AppDimensions.paddingSm,
    this.trailingMaxWidthFraction,
    this.onTap,
    this.onLongPress,
    this.actions = const [],
    this.isSelected = false,
    this.position = AppGroupPosition.single,
    this.heroTag,
    this.titlePart = EntityHeroPart.title,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final emphasized = AppTypography.emphasizedOf(context);

    final inlineActions = actions.where((a) => a.isInline).toList();
    final menuActions = actions.where((a) => !a.isInline).toList();

    final hasActionButtons = inlineActions.isNotEmpty || menuActions.isNotEmpty;
    // Beside a trailing block the title is left with a third of a phone's width, which at
    // large text is five letters. There the trailing block takes a line of its own below.
    final trailingBelow =
        trailing != null && AppDimensions.isLargeText(context);
    final rightPadding = hasActionButtons
        ? AppDimensions.paddingNone
        : AppDimensions.paddingLg;

    final content = Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppDimensions.paddingLg,
        end: rightPadding,
        top: AppDimensions.paddingMd,
        bottom: AppDimensions.paddingMd,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: footer != null
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, rowConstraints) {
                  final trailingFraction =
                      trailingMaxWidthFraction ??
                      (hasActionButtons ? 0.42 : 0.48);
                  final trailingMaxWidth = rowConstraints.maxWidth.isFinite
                      ? rowConstraints.maxWidth * trailingFraction
                      : double.infinity;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      EntityHero(
                        tag: heroTag,
                        part: EntityHeroPart.avatar,
                        child: leading ?? _buildLeading(theme),
                      ),
                      AppSpacings.gapLg,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            EntityHero(
                              tag: heroTag,
                              part: titlePart,
                              child: Text(
                                title,
                                style: emphasized.titleMedium,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            ?subtitle,
                          ],
                        ),
                      ),
                      if ((trailing != null && !trailingBelow) ||
                          hasActionButtons)
                        AppSpacings.gapSm,
                      if (trailing != null && !trailingBelow)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: trailingMaxWidth,
                          ),
                          child: trailing!,
                        ),
                      for (final action in inlineActions)
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: AppDimensions.minTapTarget,
                            minHeight: AppDimensions.minTapTarget,
                            maxWidth: AppDimensions.minTapTarget,
                            maxHeight: AppDimensions.minTapTarget,
                          ),
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: EdgeInsets.zero,
                          ),
                          icon: action.icon,
                          iconSize: AppDimensions.iconMd,
                          tooltip: action.label,
                          color: action.isDestructive
                              ? theme.colorScheme.error
                              : theme.colorScheme.primary,
                          onPressed: action.onTap,
                        ),
                      if (menuActions.isNotEmpty)
                        AppMenu(
                          entries: [
                            for (final action in menuActions)
                              AppMenuEntry(
                                label: action.label,
                                icon: action.icon,
                                isDestructive: action.isDestructive,
                                onPressed: action.onTap,
                              ),
                          ],
                          anchorBuilder: (context, open) => IconButton(
                            padding: EdgeInsets.zero,
                            icon: const AppIcon(
                              HugeIcons.strokeRoundedMoreVertical,
                              size: AppDimensions.iconMd,
                            ),
                            iconSize: AppDimensions.iconMd,
                            tooltip: t.common.moreOptions,
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              minimumSize: const Size(
                                AppDimensions.minTapTarget,
                                AppDimensions.minTapTarget,
                              ),
                              maximumSize: const Size(
                                AppDimensions.minTapTarget,
                                AppDimensions.minTapTarget,
                              ),
                              padding: EdgeInsets.zero,
                            ),
                            onPressed: open,
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (trailingBelow)
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    top: AppDimensions.paddingSm,
                    end: hasActionButtons
                        ? AppDimensions.paddingLg
                        : AppDimensions.paddingNone,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: trailing,
                  ),
                ),
            ],
          ),
          if (footer != null)
            Padding(
              // Align footer's trailing edge with the 16dp horizontal grid.
              padding: EdgeInsetsDirectional.only(
                top: footerSpacing,
                end: hasActionButtons
                    ? AppDimensions.paddingLg
                    : AppDimensions.paddingNone,
              ),
              child: footer,
            ),
        ],
      ),
    );

    return AppGroupTile(
      position: position,
      selected: isSelected,
      onTap: onTap,
      onLongPress: onLongPress,
      child: indicatorColor == null
          ? content
          : Stack(
              fit: StackFit.passthrough,
              children: [
                content,
                PositionedDirectional(
                  start: 0,
                  top: 0,
                  bottom: 0,
                  width: AppDimensions.borderLg,
                  child: ColoredBox(color: indicatorColor!),
                ),
              ],
            ),
    );
  }

  Widget _buildLeading(ThemeData theme) {
    final text = leadingText;
    if (leadingIcon == null && text != null) {
      return EntityAvatar(
        text: text,
        subtext: leadingSubtext,
        shape: leadingShape,
        backgroundColor: leadingBackgroundColor,
        foregroundColor: leadingForegroundColor,
      );
    }
    return AppShapeAvatar(
      size: AppDimensions.avatarMd,
      shape: leadingShape,
      backgroundColor:
          leadingBackgroundColor ?? theme.colorScheme.primaryContainer,
      foregroundColor:
          leadingForegroundColor ?? theme.colorScheme.onPrimaryContainer,
      child: leadingIcon ?? const SizedBox.shrink(),
    );
  }
}
