import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';

import 'package:skeletonizer/skeletonizer.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_surfaces.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/expressive/app_entrance.dart';
import 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart';
import 'package:postfolio/core/widgets/feedback/app_dialogs.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/widgets/layout/app_bar_title.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';
import 'package:postfolio/core/widgets/entity/entity_list_tile.dart'
    show EntityAction;
import 'package:postfolio/core/widgets/expressive/app_menu.dart';
import 'package:postfolio/core/widgets/expressive/app_refresh_indicator.dart';
import 'package:postfolio/core/widgets/entity/entity_avatar.dart';
import 'package:postfolio/core/widgets/entity/entity_hero.dart';
import 'package:postfolio/core/widgets/shells/supporting_pane_scaffold.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

export 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart'
    show AppAvatarShape;
export 'package:postfolio/core/widgets/entity/entity_list_tile.dart'
    show EntityAction;

class EntityDetailScaffold extends StatelessWidget {
  final String appBarTitle;
  final VoidCallback onEdit;
  final Future<String?> Function() onDelete;
  final String deleteDialogTitle;
  final String deleteDialogContent;
  final Widget header;
  final List<Widget> body;

  /// Optional secondary workspace sections placed beside [header] + [body] on
  /// wide screens (`>= 840 dp`) via [SupportingPaneScaffold]. On narrow screens
  /// (or when [embedded] is true), these flow seamlessly below [body] unless
  /// [stackedBody] provides a dedicated single-column arrangement (such as a
  /// segmented tab switcher).
  final List<Widget>? secondaryBody;

  /// Optional single-column body rendered below [header] whenever the detail
  /// screen is stacked (narrow viewport, large text, or [embedded] inside a
  /// List-Detail pane). Keeps the split-workspace breakpoint owned inside
  /// [EntityDetailScaffold] / [SupportingPaneScaffold].
  final List<Widget>? stackedBody;
  final VoidCallback? onBack;
  final Widget? floatingActionButton;

  /// Actions of the overflow menu, listed above Delete with their labels.
  final List<EntityAction> menuActions;

  /// Optional leading action controls placed before Expand/Edit/More in the
  /// detail AppBar (used on desktop to promote entity-scoped Create menus out
  /// of floating FABs so bottom rows are never occluded).
  final List<Widget> headerActions;

  /// Reloads what the screen shows. When set, the body can be pulled down to refresh.
  final Future<void> Function()? onRefresh;

  /// Whether [body] is built from a record that is still loading, while [header] already
  /// shows the real entity (from its row in a list). The body is drawn as a placeholder
  /// and the header as it is.
  final bool bodyLoading;

  /// True when rendered inside the right pane of a [ListDetailScaffold].
  /// Suppresses root [PopScope], uses a pane action bar instead of a back-arrow
  /// [AppBar], and optionally exposes [onExpandFullScreen].
  final bool embedded;

  /// Opens this entity on its full standalone detail route when [embedded] is true.
  final VoidCallback? onExpandFullScreen;

  /// Max canvas width when rendered as a standalone 2-pane [SupportingPaneScaffold].
  /// Defaults to [AppPageWidth.workspace] (`1120 dp`) so key-value rows stay compact.
  final AppPageWidth expandedWidth;

  const EntityDetailScaffold({
    super.key,
    required this.appBarTitle,
    required this.onEdit,
    required this.onDelete,
    required this.deleteDialogTitle,
    required this.deleteDialogContent,
    required this.header,
    required this.body,
    this.secondaryBody,
    this.stackedBody,
    this.onBack,
    this.floatingActionButton,
    this.menuActions = const [],
    this.headerActions = const [],
    this.onRefresh,
    this.bodyLoading = false,
    this.embedded = false,
    this.onExpandFullScreen,
    this.expandedWidth = AppPageWidth.workspace,
  });

  void _confirmDelete(BuildContext context) async {
    final confirmed = await AppDialogs.confirmDelete(
      context,
      title: deleteDialogTitle,
      content: deleteDialogContent,
    );

    if (confirmed != true || !context.mounted) return;

    final error = await onDelete();
    if (!context.mounted) return;

    if (error == null) {
      if (onBack != null) {
        onBack!();
      } else if (!embedded) {
        Navigator.of(context).maybePop();
      }
    } else {
      AppFeedback.showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final scaffold = Scaffold(
      backgroundColor: embedded ? theme.colorScheme.page : null,
      appBar: _buildAppBar(theme, context),
      body: SelectionArea(child: _buildBody(context, theme)),
      floatingActionButton: floatingActionButton,
    );

    if (embedded) return scaffold;

    return PopScope(
      canPop: onBack == null,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        onBack?.call();
      },
      child: scaffold,
    );
  }

  PreferredSizeWidget _buildAppBar(ThemeData theme, BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: !embedded,
      title: AppBarTitle(appBarTitle),
      leading: embedded
          ? null
          : onBack != null
          ? BackButton(onPressed: onBack)
          : null, // Let Scaffold handle default
      actions: [
        if (headerActions.isNotEmpty) ...[...headerActions, AppSpacings.gapXs],
        if (embedded && onExpandFullScreen != null)
          IconButton(
            key: const ValueKey('entity_detail_expand_button'),
            tooltip: t.common.openFullScreen,
            icon: const AppIcon(
              HugeIcons.strokeRoundedArrowExpand,
              size: AppDimensions.iconMd,
            ),
            onPressed: onExpandFullScreen,
          ),
        IconButton.filledTonal(
          // See FormAppBar: inside an app bar the tonal variant needs its foreground set
          // explicitly.
          style: IconButton.styleFrom(
            foregroundColor: theme.colorScheme.onSecondaryContainer,
          ),
          tooltip: t.common.edit,
          icon: const AppIcon(
            HugeIcons.strokeRoundedEdit02,
            size: AppDimensions.iconMd,
          ),
          onPressed: onEdit,
        ),
        AppMenu(
          entries: [
            for (final action in menuActions)
              AppMenuEntry(
                label: action.label,
                icon: action.icon,
                onPressed: action.onTap,
              ),
            AppMenuEntry(
              label: t.common.delete,
              icon: const AppIcon(
                HugeIcons.strokeRoundedDelete02,
                size: AppDimensions.iconSm,
              ),
              isDestructive: true,
              onPressed: () => _confirmDelete(context),
            ),
          ],
          anchorBuilder: (context, open) => IconButton(
            key: const ValueKey('entity_detail_more_button'),
            tooltip: t.common.moreOptions,
            icon: const AppIcon(
              HugeIcons.strokeRoundedMoreVertical,
              size: AppDimensions.iconMd,
            ),
            onPressed: open,
          ),
        ),
        const SizedBox(width: AppDimensions.paddingXs),
      ],
    );
  }

  List<Widget> _wrapSections(
    List<Widget> sections, {
    required Object? heroTag,
    required bool staggerEntrance,
    required int startIndex,
  }) {
    var staggerIndex = startIndex;
    return [
      for (final section in sections)
        if (section is SizedBox && section.child == null)
          section
        else
          () {
            Widget wrapped = EntityHeroFollower(
              tag: heroTag,
              child: bodyLoading
                  ? Skeletonizer(enabled: true, child: section)
                  : section,
            );
            if (staggerEntrance) {
              final delay = AppMotion.stagger * staggerIndex++;
              wrapped = AppEntrance(delay: delay, child: wrapped);
            }
            return wrapped;
          }(),
    ];
  }

  Widget _buildBody(BuildContext context, ThemeData theme) {
    final header = this.header;
    // The sections wait, with the rest of the head, for the parts that travel to it: from
    // a row low on the screen those parts would cross the sections as they fade in.
    final heroTag = header is EntityDetailHeader ? header.heroTag : null;
    // When arriving via a Hero flight, `EntityHeroFollower` owns the arrival; skip the
    // competing entrance stagger so motion does not race or break back-swipe symmetry.
    final staggerEntrance =
        heroTag == null &&
        !embedded &&
        !MediaQuery.disableAnimationsOf(context);

    final secondary = secondaryBody;
    final hasSecondary = secondary != null && secondary.isNotEmpty;

    final bottomPadding =
        (floatingActionButton != null
            ? AppDimensions.listBottomPaddingFAB
            : AppDimensions.paddingLg) +
        MediaQuery.viewPaddingOf(context).bottom;

    final onRefresh = this.onRefresh;
    if (hasSecondary && !embedded) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final isSplit = SupportingPaneScaffold.canSplit(
            context,
            availableWidth: constraints.maxWidth,
          );
          if (!isSplit && stackedBody != null) {
            return _buildSingleColumn(
              context,
              header: header,
              sections: _wrapSections(
                stackedBody!,
                heroTag: heroTag,
                staggerEntrance: staggerEntrance,
                startIndex: 0,
              ),
              bottomPadding: bottomPadding,
              onRefresh: onRefresh,
            );
          }
          final wrappedPrimary = _wrapSections(
            body,
            heroTag: heroTag,
            staggerEntrance: staggerEntrance,
            startIndex: 0,
          );
          final wrappedSecondary = _wrapSections(
            secondary,
            heroTag: heroTag,
            staggerEntrance: staggerEntrance,
            startIndex: body
                .where((w) => w is! SizedBox || w.child != null)
                .length,
          );
          return SupportingPaneScaffold(
            supportingPosition: SupportingPanePosition.start,
            supportingFirstWhenStacked: true,
            expandedWidth: expandedWidth,
            onRefresh: onRefresh,
            bottomPadding: bottomPadding,
            supporting: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                if (wrappedPrimary.isNotEmpty) ...[
                  AppSpacings.gapXl,
                  ...wrappedPrimary,
                ],
              ],
            ),
            primary: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: wrappedSecondary,
            ),
          );
        },
      );
    }

    final stackedSections = stackedBody != null
        ? _wrapSections(
            stackedBody!,
            heroTag: heroTag,
            staggerEntrance: staggerEntrance,
            startIndex: 0,
          )
        : () {
            final wrappedPrimary = _wrapSections(
              body,
              heroTag: heroTag,
              staggerEntrance: staggerEntrance,
              startIndex: 0,
            );
            final wrappedSecondary = hasSecondary
                ? _wrapSections(
                    secondary,
                    heroTag: heroTag,
                    staggerEntrance: staggerEntrance,
                    startIndex: body
                        .where((w) => w is! SizedBox || w.child != null)
                        .length,
                  )
                : const <Widget>[];
            return [
              ...wrappedPrimary,
              if (wrappedSecondary.isNotEmpty) ...[
                if (wrappedPrimary.isNotEmpty) AppSpacings.gapLg,
                ...wrappedSecondary,
              ],
            ];
          }();

    return _buildSingleColumn(
      context,
      header: header,
      sections: stackedSections,
      bottomPadding: bottomPadding,
      onRefresh: onRefresh,
    );
  }

  Widget _buildSingleColumn(
    BuildContext context, {
    required Widget header,
    required List<Widget> sections,
    required double bottomPadding,
    required Future<void> Function()? onRefresh,
  }) {
    final items = <Widget>[
      header,
      if (sections.isNotEmpty) ...[AppSpacings.gapXl, ...sections],
    ];

    final pageMargin = WindowLayout.pageMarginOf(context);

    final list = ListView(
      primary: !embedded,
      // A short screen must still be draggable for the pull to start.
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        pageMargin,
        AppDimensions.paddingSm,
        pageMargin,
        bottomPadding,
      ),
      children: [
        AppPageContainer(
          width: AppPageWidth.reading,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: items,
          ),
        ),
      ],
    );

    return onRefresh == null
        ? list
        : AppRefreshIndicator(onRefresh: onRefresh, child: list);
  }
}

/// The head of a detail screen: a Material shape with the entity's initial or code beside
/// its name, with an optional supporting line, badge, block and actions.
///
/// It is one row, not a centred hero. A screen's worth of avatar and headline pushed what
/// the screen is opened for (the next due amount, the contact details) past the middle of
/// a phone.
class EntityDetailHeader extends StatelessWidget {
  final Widget? avatarChild;
  final String? avatarText;
  final String? avatarSubtext;
  final Color? avatarBackgroundColor;
  final Color? avatarForegroundColor;
  final AppAvatarShape avatarShape;
  final AppAvatarShape? avatarOpensFrom;
  final String title;

  /// Under the title, beside the avatar. At large text it takes the full width under the
  /// avatar's row instead: beside the avatar a phone number or a scheme name breaks in two.
  final Widget? subtitle;

  /// At the end of the title's row; under the subtitle at large text.
  final Widget? badge;

  /// A full-width block under the avatar's row, e.g. a progress summary.
  final Widget? footer;
  final List<Widget> bottomActions;

  /// Identifies the entity and the row that opened the screen (`EntityHero.tagFrom`). The
  /// avatar and the title travel here from that row; a part of the [subtitle] that the
  /// row shows too wraps itself in an [EntityHero]. Everything else in the header, and
  /// the sections under it, wait for them to land ([EntityHeroFollower]). Null while the
  /// header shows a placeholder, and when no row opened the screen.
  final Object? heroTag;

  const EntityDetailHeader({
    super.key,
    this.avatarChild,
    this.avatarText,
    this.avatarSubtext,
    this.avatarBackgroundColor,
    this.avatarForegroundColor,
    this.avatarShape = AppAvatarShape.cookie9,
    this.avatarOpensFrom,
    required this.title,
    this.subtitle,
    this.badge,
    this.footer,
    this.bottomActions = const [],
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final emphasized = AppTypography.emphasizedOf(context);
    // At large text only the title stays beside the avatar; the rest needs the width.
    final stacked = AppDimensions.isLargeText(context);
    final titleText = EntityHero(
      tag: heroTag,
      part: EntityHeroPart.title,
      child: Text(title, style: emphasized.titleLarge),
    );
    // The parts the row does not show wait for the ones that travel from it.
    Widget? waiting(Widget? part) =>
        part == null ? null : EntityHeroFollower(tag: heroTag, child: part);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            EntityHero(
              tag: heroTag,
              part: EntityHeroPart.avatar,
              child: _buildAvatar(theme),
            ),
            AppSpacings.gapLg,
            Expanded(
              child: stacked
                  // Aligned, so the title's box is as wide as the title and no wider.
                  ? Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: titleText,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [titleText, ?waiting(subtitle)],
                    ),
            ),
            if (badge != null && !stacked) ...[
              AppSpacings.gapSm,
              ?waiting(badge),
            ],
          ],
        ),
        if (stacked)
          for (final line in [waiting(subtitle), waiting(badge)].nonNulls) ...[
            AppSpacings.gapXs,
            Align(alignment: AlignmentDirectional.centerStart, child: line),
          ],
        if (footer != null) ...[AppSpacings.gapMd, ?waiting(footer)],
        if (bottomActions.isNotEmpty) ...[
          AppSpacings.gapMd,
          ?waiting(
            Wrap(
              spacing: AppDimensions.paddingSm,
              runSpacing: AppDimensions.paddingSm,
              children: bottomActions,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAvatar(ThemeData theme) {
    final text = avatarText;
    if (avatarChild == null && text != null) {
      return EntityAvatar(
        text: text,
        subtext: avatarSubtext,
        shape: avatarShape,
        opensFrom: avatarOpensFrom,
        backgroundColor: avatarBackgroundColor,
        foregroundColor: avatarForegroundColor,
        prominence: 1,
      );
    }
    return AppShapeAvatar(
      size: AppDimensions.avatarLg,
      shape: avatarShape,
      opensFrom: avatarOpensFrom,
      backgroundColor:
          avatarBackgroundColor ?? theme.colorScheme.primaryContainer,
      foregroundColor:
          avatarForegroundColor ?? theme.colorScheme.onPrimaryContainer,
      child: avatarChild ?? const SizedBox.shrink(),
    );
  }
}
