import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/expressive/app_group.dart';
import 'package:postfolio/core/widgets/expressive/app_shape_avatar.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/extensions/string_extension.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/widgets/entity/entity_hero.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

/// The heading above a group of rows on a detail screen.
class DetailSectionTitle extends StatelessWidget {
  const DetailSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.paddingLg,
        AppDimensions.paddingSm,
        AppDimensions.paddingLg,
        AppDimensions.paddingSm,
      ),
      child: Text(
        title,
        style: AppTypography.emphasizedOf(context).titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

/// A titled group of detail rows.
///
/// Each child becomes one row of a grouped list (see [AppGroup]); the seams between rows
/// replace divider lines, so callers pass rows only. A [DetailItem] that hides itself
/// because it has no value is left out, so it does not leave an empty row behind.
class DetailSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const DetailSection({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final child in children)
        if (!(child is DetailItem && child.isHidden)) child,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailSectionTitle(title),
        AppGroup(children: rows),
      ],
    );
  }
}

class DetailItem extends StatefulWidget {
  final String label;
  final String? value;
  final String? copyValue;
  final bool hideIfNull;
  final bool masked;
  final String? maskedValue;
  final Widget? icon;
  final VoidCallback? onTap;
  final Widget? trailing;

  const DetailItem({
    super.key,
    required this.label,
    this.value,
    this.copyValue,
    this.hideIfNull = false,
    this.masked = false,
    this.maskedValue,
    this.icon,
    this.onTap,
    this.trailing,
  });

  /// True when the row has no value and was asked to hide in that case.
  bool get isHidden => hideIfNull && !value.isUsable;

  @override
  State<DetailItem> createState() => _DetailItemState();
}

class _DetailItemState extends State<DetailItem> {
  bool _revealed = false;

  @override
  void didUpdateWidget(covariant DetailItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!oldWidget.masked && widget.masked) ||
        oldWidget.value != widget.value) {
      _revealed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isHidden) {
      return const SizedBox.shrink();
    }

    final usableValue = widget.value.usableOrNull;
    final displayValue = usableValue ?? t.common.notProvided;
    final isMaskedActive =
        widget.masked && widget.maskedValue.isUsable && usableValue != null;
    final shownValue = isMaskedActive && !_revealed
        ? widget.maskedValue!
        : displayValue;
    final effectiveCopy = widget.copyValue.usableOrNull;

    // A trailing icon button ends its row 4dp from the edge: its icon is then centred
    // where a chevron is, 28dp in. With the row's 16dp it sat 12dp further in than the
    // chevron of the row above it.
    final endsWithActionButton =
        (effectiveCopy != null || isMaskedActive) &&
        widget.trailing == null &&
        widget.onTap == null;

    Widget content = ConstrainedBox(
      // One height for every row. A row with a copy button was 72dp and its neighbours
      // 68dp.
      constraints: const BoxConstraints(minHeight: AppDimensions.rowMinHeight),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: AppDimensions.paddingLg,
          end: endsWithActionButton
              ? AppDimensions.paddingXs
              : AppDimensions.paddingLg,
          top: AppDimensions.paddingMd,
          bottom: AppDimensions.paddingMd,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (widget.icon != null) ...[
              IconTheme(
                data: IconThemeData(
                  size: AppDimensions.iconMd,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                child: widget.icon!,
              ),
              AppSpacings.gapMd,
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  AppSpacings.gapXs,
                  Text(
                    shownValue,
                    style: AppTypography.emphasizedOf(context).bodyLarge
                        ?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                  ),
                ],
              ),
            ),
            if (isMaskedActive)
              IconButton(
                key: ValueKey('toggle_mask_${widget.label}'),
                tooltip: _revealed ? t.common.hide : t.common.show,
                icon: AppIcon(
                  _revealed
                      ? HugeIcons.strokeRoundedViewOffSlash
                      : HugeIcons.strokeRoundedView,
                  size: AppDimensions.iconSm,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                onPressed: () => setState(() => _revealed = !_revealed),
              ),
            if (effectiveCopy != null)
              IconButton(
                key: ValueKey('copy_${widget.label}'),
                tooltip: t.common.copy,
                icon: AppIcon(
                  HugeIcons.strokeRoundedCopy01,
                  size: AppDimensions.iconSm,
                  color: Theme.of(context).colorScheme.primary,
                ),
                onPressed: () {
                  AppHaptics.light(context);
                  Clipboard.setData(ClipboardData(text: effectiveCopy));
                  AppFeedback.showSuccess(context, t.common.copiedToClipboard);
                },
              ),
            ?widget.trailing,
            if (widget.onTap != null && widget.trailing == null)
              AppIcon(
                HugeIcons.strokeRoundedArrowRight01,
                size: AppDimensions.iconMd,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );

    if (widget.onTap != null) {
      return InkWell(onTap: widget.onTap, child: content);
    }

    return content;
  }
}

/// Stat cards side by side, all as tall as the tallest. Stacks cleanly when the
/// parent container is too narrow for [children] or above [AppDimensions.largeTextScale].
class DetailStatRow extends StatelessWidget {
  const DetailStatRow({
    super.key,
    required this.children,
    this.minCardWidth = AppDimensions.minStatCardWidth,
  });

  final List<Widget> children;
  final double minCardWidth;

  @override
  Widget build(BuildContext context) {
    final largeText = AppDimensions.isLargeText(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final requiredWidth =
            children.length * minCardWidth +
            (children.length - 1) * AppDimensions.paddingSm;
        final stack = largeText || constraints.maxWidth < requiredWidth;
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppDimensions.paddingSm,
            children: children,
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            // 8dp between tiles side by side, as on the dashboard and the Monthly Hub.
            spacing: AppDimensions.paddingSm,
            children: [for (final child in children) Expanded(child: child)],
          ),
        );
      },
    );
  }
}

/// A headline figure with its name above it. Lay several out with [DetailStatRow].
class DetailStatCard extends StatelessWidget {
  final String title;
  final String value;
  final Color? backgroundColor;
  final Color? textColor;

  /// Set when the figure is also on the row that opened the screen: it travels here from
  /// that row (`EntityHero.tagFrom`).
  final Object? heroTag;

  const DetailStatCard({
    super.key,
    required this.title,
    required this.value,
    this.backgroundColor,
    this.textColor,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = backgroundColor ?? theme.colorScheme.primaryContainer;
    final fg = textColor ?? theme.colorScheme.onPrimaryContainer;

    return Material(
      color: bg,
      shape: AppShapes.rounded(AppShapes.groupOuter),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.labelLarge?.copyWith(
                color: fg.withValues(alpha: AppDimensions.opacitySecondary),
              ),
            ),
            AppSpacings.gapSm,
            // Amounts must stay on one line; shrink rather than wrap in a narrow card.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: EntityHero(
                tag: heroTag,
                part: EntityHeroPart.amount,
                child: Text(
                  value,
                  maxLines: 1,
                  style: AppTypography.emphasizedOf(context).headlineSmall
                      ?.copyWith(color: fg),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A [DetailStatCard] whose figure is a rupee amount.
class DetailAmountCard extends StatelessWidget {
  final String title;
  final double amount;
  final Color? backgroundColor;
  final Color? textColor;

  /// See [DetailStatCard.heroTag].
  final Object? heroTag;

  const DetailAmountCard({
    super.key,
    required this.title,
    required this.amount,
    this.backgroundColor,
    this.textColor,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    return DetailStatCard(
      title: title,
      value: amount.toRupeeFormat(),
      backgroundColor: backgroundColor,
      textColor: textColor,
      heroTag: heroTag,
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String status;
  final bool? isClosed;
  final bool isDiscontinued;
  final bool compact;
  final MaturityUrgency urgency;
  final String? relativeTimeText;

  const StatusBadge({
    super.key,
    required this.status,
    this.isClosed,
    this.isDiscontinued = false,
    this.compact = false,
    this.urgency = MaturityUrgency.normal,
    this.relativeTimeText,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final emphasized = AppTypography.emphasizedOf(context);
    final financial = AppFinancialColors.of(context);
    final closed = isClosed ?? status.toLowerCase() == 'closed';

    final Color bgColor;
    final Color fgColor;

    if (closed) {
      bgColor = colorScheme.surfaceContainerHighest;
      fgColor = colorScheme.onSurfaceVariant;
    } else if (urgency == MaturityUrgency.matured) {
      bgColor = financial.overdue.container;
      fgColor = financial.overdue.onContainer;
    } else if (urgency == MaturityUrgency.maturingSoon || isDiscontinued) {
      bgColor = financial.warning.container;
      fgColor = financial.warning.onContainer;
    } else {
      bgColor = colorScheme.primaryContainer;
      fgColor = colorScheme.onPrimaryContainer;
    }

    final displayText =
        !closed &&
            !isDiscontinued &&
            (urgency == MaturityUrgency.maturingSoon ||
                urgency == MaturityUrgency.matured) &&
            relativeTimeText != null
        ? relativeTimeText!
        : status;

    return Container(
      padding: compact
          ? const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingSm,
              vertical: AppDimensions.paddingXs,
            )
          : const EdgeInsets.symmetric(
              horizontal: AppDimensions.paddingMd,
              vertical: AppDimensions.paddingXs,
            ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppShapes.extraExtraLarge),
      ),
      child: Text(
        displayText,
        style: (compact ? emphasized.labelSmall : emphasized.labelMedium)
            ?.copyWith(color: fgColor),
      ),
    );
  }
}

class KvpMultiplierBanner extends StatelessWidget {
  final String doublesInText;

  const KvpMultiplierBanner({super.key, required this.doublesInText});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.tertiaryContainer,
      shape: AppShapes.rounded(AppShapes.large),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingLg),
        child: Row(
          children: [
            AppShapeAvatar(
              shape: AppAvatarShape.sunny,
              backgroundColor: scheme.surface.withValues(
                alpha: AppDimensions.opacitySubtle,
              ),
              foregroundColor: scheme.onTertiaryContainer,
              child: const AppIcon(
                HugeIcons.strokeRoundedRocket01,
                size: AppDimensions.iconMd,
              ),
            ),
            AppSpacings.gapLg,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.common.moneyMultiplier,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onTertiaryContainer.withValues(
                        alpha: AppDimensions.opacitySecondary,
                      ),
                    ),
                  ),
                  Text(
                    doublesInText,
                    style: AppTypography.emphasizedOf(context).titleLarge
                        ?.copyWith(color: scheme.onTertiaryContainer),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
