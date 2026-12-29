import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/models/base_deposit.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/widgets/entity/detail_components.dart';
import 'package:postfolio/core/widgets/entity/entity_hero.dart';
import 'package:postfolio/core/widgets/entity/entity_list_tile.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

/// The avatar shape that stands for each scheme, so a scheme is recognisable by outline as
/// well as by its short code.
extension OneTimeSchemeAvatarShape on OneTimeSchemeType {
  AppAvatarShape get avatarShape => switch (this) {
    OneTimeSchemeType.timeDeposit => AppAvatarShape.cookie4,
    OneTimeSchemeType.monthlyIncomeScheme => AppAvatarShape.clover4,
    OneTimeSchemeType.nationalSavingsCertificate => AppAvatarShape.pentagon,
    OneTimeSchemeType.kisanVikasPatra => AppAvatarShape.sunny,
  };
}

extension RecurringSchemeAvatarShape on RecurringSchemeType {
  AppAvatarShape get avatarShape => switch (this) {
    RecurringSchemeType.recurringDeposit => AppAvatarShape.cookie12,
  };
}

/// A deposit row for list screens: scheme avatar, holder and account, then the amount,
/// maturity date and status on the trailing side. Deposits that have matured or are about
/// to are marked with a coloured bar and a countdown line.
///
/// One-time and recurring deposits share this row; they differ in the avatar and in which
/// amount they show.
class DepositListTile extends StatelessWidget {
  const DepositListTile({
    super.key,
    required this.title,
    required this.subtitle,
    this.note,
    required this.avatarText,
    this.avatarSubtext,
    required this.avatarShape,
    required this.avatarBackgroundColor,
    required this.avatarForegroundColor,
    required this.amount,
    required this.amountColor,
    required this.statusLabel,
    required this.isActive,
    required this.isClosed,
    this.isDiscontinued = false,
    required this.urgency,
    required this.relativeTimeText,
    required this.maturityDate,
    this.position = AppGroupPosition.single,
    this.isSelected = false,
    this.heroTag,
    this.titleIsAccount = false,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.onToggleStatus,
    this.onDiscontinue,
    this.onRevive,
  });

  /// Identifies the deposit and the row (`EntityHero.tagFrom`). The avatar, the customer's
  /// name and the account number travel to the head of the deposit's screen, which has the
  /// name over the number as the row does, and the amount to the first figure under it.
  final Object? heroTag;

  /// Whether [title] is the account number. Otherwise [subtitle] is.
  final bool titleIsAccount;

  final String title;
  final String subtitle;
  final String? note;
  final String avatarText;
  final String? avatarSubtext;
  final AppAvatarShape avatarShape;
  final Color avatarBackgroundColor;
  final Color avatarForegroundColor;
  final double amount;
  final Color amountColor;
  final String statusLabel;
  final bool isActive;
  final bool isClosed;
  final bool isDiscontinued;
  final MaturityUrgency urgency;
  final String relativeTimeText;
  final DateTime maturityDate;
  final AppGroupPosition position;
  final bool isSelected;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onToggleStatus;
  final VoidCallback? onDiscontinue;
  final VoidCallback? onRevive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final financial = AppFinancialColors.of(context);
    final emphasized = AppTypography.emphasizedOf(context);

    final trimmedNote = BaseDeposit.normalizeNote(note);

    final needsAttention =
        urgency == MaturityUrgency.maturingSoon ||
        urgency == MaturityUrgency.matured;
    final attentionColor = urgency == MaturityUrgency.matured
        ? financial.overdue.onContainer
        : financial.warning.onContainer;
    final Color? indicatorColor = switch (urgency) {
      MaturityUrgency.matured => financial.overdue.accent,
      MaturityUrgency.maturingSoon => financial.warning.accent,
      _ => null,
    };

    return EntityListTile(
      position: position,
      isSelected: isSelected,
      heroTag: heroTag,
      // On the deposit's screen the account number is the line under the title.
      titlePart: titleIsAccount
          ? EntityHeroPart.subtitle
          : EntityHeroPart.title,
      indicatorColor: indicatorColor,
      leadingText: avatarText,
      leadingSubtext: avatarSubtext,
      leadingShape: avatarShape,
      leadingBackgroundColor: avatarBackgroundColor,
      leadingForegroundColor: avatarForegroundColor,
      title: title,
      subtitle: Padding(
        padding: const EdgeInsets.only(top: AppDimensions.paddingXs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (trimmedNote != null) ...[
              Text(
                trimmedNote,
                style: emphasized.bodySmall?.copyWith(color: scheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle.isNotEmpty) AppSpacings.gapXxs,
            ],
            if (subtitle.isNotEmpty)
              EntityHero(
                tag: titleIsAccount ? null : heroTag,
                part: EntityHeroPart.subtitle,
                child: Text(
                  subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (needsAttention) ...[
              if (subtitle.isNotEmpty || trimmedNote != null) AppSpacings.gapXs,
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppIcon(
                    HugeIcons.strokeRoundedTimer02,
                    size: AppDimensions.iconSm,
                    color: attentionColor,
                  ),
                  AppSpacings.gapXs,
                  // Wraps rather than being cut: beside the amount there is room for
                  // "Matured 14 …", which drops the word that says whether it is past.
                  Flexible(
                    child: Text(
                      relativeTimeText,
                      style: emphasized.bodySmall?.copyWith(
                        color: attentionColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      onTap: onTap,
      trailing: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            EntityHero(
              tag: heroTag,
              part: EntityHeroPart.amount,
              child: Text(
                amount.toRupeeFormat(),
                style: emphasized.titleMedium?.copyWith(color: amountColor),
              ),
            ),
            AppSpacings.gapXs,
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(
                  HugeIcons.strokeRoundedCalendar01,
                  size: AppDimensions.iconSm,
                  color: scheme.onSurfaceVariant,
                ),
                AppSpacings.gapXs,
                Text(
                  maturityDate.toAppFormat(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            // Only a status that is not the usual one. The lists open filtered to Active,
            // so the badge was on every row; what is close to maturity is said by the
            // row's bar and the line under its title.
            if (!isActive) ...[
              AppSpacings.gapXs,
              StatusBadge(
                status: statusLabel,
                isClosed: isClosed,
                isDiscontinued: isDiscontinued,
                compact: true,
                urgency: urgency,
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (isActive && onDiscontinue != null)
          EntityAction(
            label: t.lifecycle.discontinueRd,
            icon: const AppIcon(
              HugeIcons.strokeRoundedPause,
              size: AppDimensions.iconMd,
            ),
            onTap: onDiscontinue!,
          ),
        if (isDiscontinued && onRevive != null)
          EntityAction(
            label: t.lifecycle.reviveRd,
            icon: const AppIcon(
              HugeIcons.strokeRoundedPlay,
              size: AppDimensions.iconMd,
            ),
            onTap: onRevive!,
          ),
        if (onToggleStatus != null)
          if (!isClosed)
            EntityAction(
              label: t.common.closeDeposit,
              icon: const AppIcon(
                HugeIcons.strokeRoundedCheckmarkBadge01,
                size: AppDimensions.iconMd,
              ),
              onTap: onToggleStatus!,
            )
          else
            EntityAction(
              label: t.common.reopenDeposit,
              icon: const AppIcon(
                HugeIcons.strokeRoundedArrowTurnBackward,
                size: AppDimensions.iconMd,
              ),
              onTap: onToggleStatus!,
            ),
        if (onEdit != null) EntityAction.edit(onTap: onEdit!),
        if (onDelete != null) EntityAction.delete(onTap: onDelete!),
      ],
    );
  }
}
