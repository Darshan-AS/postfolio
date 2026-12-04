import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/enums/closure_reason.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/layout/detail_components.dart';
import 'package:postfolio/i18n/strings.g.dart';

/// Renders lifecycle metadata (`Discontinued Date`, `Closure Date`, `Closure Reason`,
/// `Closure Notes`) inside a [DetailSection] on deposit detail screens when present.
class DepositLifecycleSection extends StatelessWidget {
  const DepositLifecycleSection({
    super.key,
    required this.isClosed,
    this.isDiscontinued = false,
    this.discontinuedAt,
    this.closedAt,
    this.closureReason,
    this.closureNotes,
  });

  final bool isClosed;
  final bool isDiscontinued;
  final DateTime? discontinuedAt;
  final DateTime? closedAt;
  final ClosureReason? closureReason;
  final String? closureNotes;

  bool get hasMetadata {
    final hasNotes = closureNotes?.trim().isNotEmpty ?? false;
    if (isClosed) {
      return closedAt != null ||
          closureReason != null ||
          hasNotes ||
          discontinuedAt != null;
    }
    if (isDiscontinued) {
      return discontinuedAt != null;
    }
    return false;
  }

  String _reasonText(ClosureReason reason) => switch (reason) {
    ClosureReason.matured => t.lifecycle.closureReasons.matured,
    ClosureReason.premature => t.lifecycle.closureReasons.premature,
    ClosureReason.handedOff => t.lifecycle.closureReasons.handedOff,
  };

  @override
  Widget build(BuildContext context) {
    if (!hasMetadata) return const SizedBox.shrink();

    return DetailSection(
      title: t.lifecycle.sectionTitle,
      children: [
        if (discontinuedAt != null)
          DetailItem(
            icon: const AppIcon(
              HugeIcons.strokeRoundedPause,
              size: AppDimensions.iconMd,
            ),
            label: t.lifecycle.discontinuedDateLabel,
            value: discontinuedAt!.toAppFormat(),
          ),
        if (isClosed && closedAt != null)
          DetailItem(
            icon: const AppIcon(
              HugeIcons.strokeRoundedCheckmarkBadge01,
              size: AppDimensions.iconMd,
            ),
            label: t.lifecycle.closedDateLabel,
            value: closedAt!.toAppFormat(),
          ),
        if (isClosed && closureReason != null)
          DetailItem(
            icon: const AppIcon(
              HugeIcons.strokeRoundedTag01,
              size: AppDimensions.iconMd,
            ),
            label: t.lifecycle.closureReasonLabel,
            value: _reasonText(closureReason!),
          ),
        if (isClosed && (closureNotes?.trim().isNotEmpty ?? false))
          DetailItem(
            icon: const AppIcon(
              HugeIcons.strokeRoundedNote01,
              size: AppDimensions.iconMd,
            ),
            label: t.lifecycle.closureNotesLabel,
            value: closureNotes!.trim(),
          ),
      ],
    );
  }
}
