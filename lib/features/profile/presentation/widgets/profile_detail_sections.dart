import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/string_extension.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';
import 'package:postfolio/core/widgets/entity/detail_components.dart';
import 'package:postfolio/features/profile/domain/agency_type.dart';
import 'package:postfolio/features/profile/domain/agent_profile.dart';
import 'package:postfolio/features/profile/presentation/widgets/profile_cards.dart';
import 'package:postfolio/i18n/strings.g.dart';

class ProfileContactSection extends ConsumerWidget {
  const ProfileContactSection({
    super.key,
    required this.profile,
    this.phone,
    this.email,
  });

  final AgentProfile profile;
  final String? phone;
  final String? email;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trimmedAddress = profile.address?.trim();
    return DetailSection(
      title: t.settings.profileFields.contactSection,
      children: [
        DetailItem(
          icon: const AppIcon(
            HugeIcons.strokeRoundedCall02,
            size: AppDimensions.iconMd,
          ),
          label: t.settings.profileFields.phone,
          value: phone?.toPhoneFormat(),
          copyValue: phone,
          hideIfNull: true,
        ),
        DetailItem(
          icon: const AppIcon(
            HugeIcons.strokeRoundedMail01,
            size: AppDimensions.iconMd,
          ),
          label: t.settings.profileFields.email,
          value: email,
          copyValue: email,
          hideIfNull: true,
        ),
        DetailItem(
          icon: const AppIcon(
            HugeIcons.strokeRoundedLocation01,
            size: AppDimensions.iconMd,
          ),
          label: t.settings.profileFields.address,
          value: trimmedAddress,
          hideIfNull: true,
          onTap: trimmedAddress != null && trimmedAddress.isNotEmpty
              ? () => ref
                    .read(intentServiceProvider)
                    .launchMapSearch(trimmedAddress)
              : null,
        ),
        DetailItem(
          icon: const AppIcon(
            HugeIcons.strokeRoundedCalendar01,
            size: AppDimensions.iconMd,
          ),
          label: t.settings.profileFields.dateOfBirth,
          value: profile.dateOfBirth?.toAppFormat(),
          hideIfNull: true,
        ),
      ],
    );
  }
}

class ProfileAgencySection extends StatelessWidget {
  const ProfileAgencySection({super.key, required this.profile});

  final AgentProfile profile;

  @override
  Widget build(BuildContext context) {
    return DetailSection(
      title: t.settings.profileFields.agencySection,
      children: [
        DetailItem(
          icon: const AppIcon(
            HugeIcons.strokeRoundedTicket01,
            size: AppDimensions.iconMd,
          ),
          label: t.settings.profileFields.dopAgentId,
          value: profile.agencyCode?.trim(),
          copyValue: profile.agencyCode?.trim(),
          hideIfNull: true,
        ),
        DetailItem(
          icon: const AppIcon(
            HugeIcons.strokeRoundedBuilding03,
            size: AppDimensions.iconMd,
          ),
          label: t.settings.profileFields.postOfficeBranch,
          value: profile.postOfficeBranch?.trim(),
          copyValue: profile.postOfficeBranch?.trim(),
          hideIfNull: true,
        ),
      ],
    );
  }
}

class ProfileLicensesSection extends StatelessWidget {
  const ProfileLicensesSection({
    super.key,
    required this.profile,
    required this.today,
  });

  final AgentProfile profile;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      if (profile.hasMpkbyLicenseDetails)
        ProfileLicenseTile(
          key: const ValueKey('profile_mpkby_license_card'),
          title: AgencyType.mpkby.displayName,
          licenseNo: profile.mpkbyLicenseNo?.trim(),
          validUntil: profile.mpkbyValidUntil,
          today: today,
        ),
      if (profile.hasSasLicenseDetails)
        ProfileLicenseTile(
          key: const ValueKey('profile_sas_license_card'),
          title: AgencyType.sas.displayName,
          licenseNo: profile.sasLicenseNo?.trim(),
          validUntil: profile.sasValidUntil,
          today: today,
        ),
    ];

    return DetailSection(
      title: t.settings.profileFields.licensesSection,
      children: tiles,
    );
  }
}

class ProfileKycSection extends StatelessWidget {
  const ProfileKycSection({
    super.key,
    required this.profile,
    required this.maskSensitiveIds,
  });

  final AgentProfile profile;
  final bool maskSensitiveIds;

  @override
  Widget build(BuildContext context) {
    final pan = profile.panNumber?.trim();
    final aadhaar = profile.aadhaarNumber?.trim();
    final sb = profile.commissionSbAccount?.trim();

    return DetailSection(
      title: t.settings.profileFields.kycSection,
      children: [
        DetailItem(
          icon: const AppIcon(
            HugeIcons.strokeRoundedCreditCard,
            size: AppDimensions.iconMd,
          ),
          label: t.settings.profileFields.panNumber,
          value: pan?.toPanFormat(),
          masked: maskSensitiveIds,
          maskedValue: pan?.toMaskedPanFormat(),
          copyValue: pan,
          hideIfNull: true,
        ),
        DetailItem(
          icon: const AppIcon(
            HugeIcons.strokeRoundedId,
            size: AppDimensions.iconMd,
          ),
          label: t.settings.profileFields.aadhaarNumber,
          value: aadhaar?.toAadhaarFormat(),
          masked: maskSensitiveIds,
          maskedValue: aadhaar?.toMaskedAadhaarFormat(),
          copyValue: aadhaar,
          hideIfNull: true,
        ),
        DetailItem(
          icon: const AppIcon(
            HugeIcons.strokeRoundedBank,
            size: AppDimensions.iconMd,
          ),
          label: t.settings.profileFields.commissionSbAccount,
          value: sb,
          copyValue: sb,
          hideIfNull: true,
        ),
      ],
    );
  }
}

class ProfileNotesSection extends StatelessWidget {
  const ProfileNotesSection({super.key, required this.notes});

  final String notes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DetailSection(
      title: t.settings.profileFields.notes,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.paddingLg,
            vertical: AppDimensions.paddingMd,
          ),
          child: Text(
            notes,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
