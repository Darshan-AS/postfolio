import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_financial_colors.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_installment_display_status.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Visual vocabulary for an installment month. Every heatmap cell, tile, inspector row, hub
/// pill and hub KPI tile derives colour/icon/label from here so they can never disagree.
///
/// Active financial statuses resolve from [AppFinancialColors] so no two statuses share a
/// container colour and OS wallpaper dynamic colors never invert status semantics.
typedef RDStatusVisual = ({
  Color foreground,
  Color background,

  /// Label weight hint for pills.
  bool emphasized,
  List<List<dynamic>> icon,
  String label,
});

extension RDInstallmentDisplayStatusTheme on RDInstallmentDisplayStatus {
  RDStatusVisual visualOf(BuildContext context) {
    final theme = Theme.of(context);
    return visual(theme.colorScheme, financial: AppFinancialColors.of(context));
  }

  RDStatusVisual visual(ColorScheme scheme, {AppFinancialColors? financial}) {
    final palette =
        financial ?? AppFinancialColors.forBrightness(scheme.brightness);
    final s = t.recurringDeposits.ledger.statuses;
    return switch (this) {
      RDInstallmentDisplayStatus.baseline => (
        foreground: scheme.onSurfaceVariant,
        background: scheme.surfaceContainerHigh,
        emphasized: false,
        icon: HugeIcons.strokeRoundedLockKey,
        label: s.baseline,
      ),
      RDInstallmentDisplayStatus.settled => (
        foreground: palette.settled.onContainer,
        background: palette.settled.container,
        emphasized: false,
        icon: HugeIcons.strokeRoundedCheckmarkBadge01,
        label: s.settled,
      ),
      RDInstallmentDisplayStatus.collectedPendingPo => (
        foreground: palette.inHand.onContainer,
        background: palette.inHand.container,
        emphasized: false,
        icon: HugeIcons.strokeRoundedCoins01,
        label: s.collectedPendingPo,
      ),
      RDInstallmentDisplayStatus.partiallyPaid => (
        foreground: palette.partial.onContainer,
        background: palette.partial.container,
        emphasized: false,
        icon: HugeIcons.strokeRoundedChartRing,
        label: s.partiallyPaid,
      ),
      RDInstallmentDisplayStatus.paidFromPocket => (
        foreground: palette.receivable.onContainer,
        background: palette.receivable.container,
        emphasized: false,
        icon: HugeIcons.strokeRoundedWallet02,
        label: s.paidFromPocket,
      ),
      RDInstallmentDisplayStatus.overdue => (
        foreground: palette.overdue.onContainer,
        background: palette.overdue.container,
        emphasized: true,
        icon: HugeIcons.strokeRoundedAlert01,
        label: s.overdue,
      ),
      RDInstallmentDisplayStatus.dueToday => (
        foreground: scheme.onPrimaryContainer,
        background: scheme.primaryContainer,
        emphasized: true,
        icon: HugeIcons.strokeRoundedTimer02,
        label: s.dueToday,
      ),
      // Neutral, so it has only a surface tone to stand on. A pill or avatar in this state
      // sits on rows, inset panels and sheets; the dim tone is the one that stays apart from
      // all of them in both brightnesses.
      RDInstallmentDisplayStatus.upcoming => (
        foreground: scheme.onSurfaceVariant,
        background: scheme.surfaceDim,
        emphasized: false,
        icon: HugeIcons.strokeRoundedCalendar02,
        label: s.upcoming,
      ),
      RDInstallmentDisplayStatus.stopped => (
        foreground: scheme.onSurfaceVariant,
        background: scheme.surfaceContainerHighest,
        emphasized: false,
        icon: HugeIcons.strokeRoundedPauseCircle,
        label: t.lifecycle.stoppedInstallment,
      ),
    };
  }

  /// High-contrast solid accent colour (`>= 3:1` against surface) for left-edge indicator bars
  /// and active status markers.
  Color accent(ColorScheme scheme, {AppFinancialColors? financial}) {
    final palette =
        financial ?? AppFinancialColors.forBrightness(scheme.brightness);
    return switch (this) {
      RDInstallmentDisplayStatus.settled => palette.settled.accent,
      RDInstallmentDisplayStatus.collectedPendingPo => palette.inHand.accent,
      RDInstallmentDisplayStatus.partiallyPaid => palette.partial.accent,
      RDInstallmentDisplayStatus.paidFromPocket => palette.receivable.accent,
      RDInstallmentDisplayStatus.overdue => palette.overdue.accent,
      RDInstallmentDisplayStatus.dueToday => scheme.primary,
      RDInstallmentDisplayStatus.baseline => scheme.outline,
      RDInstallmentDisplayStatus.upcoming ||
      RDInstallmentDisplayStatus.stopped => scheme.outlineVariant,
    };
  }

  /// Explicit background and foreground colours for an account's serial avatar in the Hub.
  ({Color background, Color foreground}) avatarColors(
    ColorScheme scheme, {
    AppFinancialColors? financial,
  }) {
    if (this == RDInstallmentDisplayStatus.dueToday) {
      return (background: scheme.primary, foreground: scheme.onPrimary);
    }
    final v = visual(scheme, financial: financial);
    return (background: v.background, foreground: v.foreground);
  }

  ({Color background, Color foreground}) avatarColorsOf(BuildContext context) {
    final theme = Theme.of(context);
    return avatarColors(
      theme.colorScheme,
      financial: AppFinancialColors.of(context),
    );
  }
}
