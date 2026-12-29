import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:postfolio/core/widgets/expressive/app_navigation.dart';
import 'package:postfolio/core/widgets/shells/shell_app_bar.dart';
import 'package:postfolio/core/widgets/layout/tab_scroll_scope.dart';
import 'package:postfolio/features/app_update/presentation/controllers/app_update_controller.dart';
import 'package:postfolio/features/app_update/presentation/widgets/app_update_banner.dart';
import 'package:postfolio/features/contacts_sync/presentation/controllers/contacts_sync_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/profile/presentation/widgets/agent_avatar.dart';
import 'package:postfolio/features/whats_new/presentation/controllers/whats_new_controller.dart';
import 'package:postfolio/features/whats_new/presentation/widgets/whats_new_sheet.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/theme/app_motion.dart';
import 'package:postfolio/core/theme/app_shapes.dart';
import 'package:postfolio/core/theme/app_typography.dart';
import 'package:postfolio/core/utils/app_haptics.dart';
import 'package:postfolio/core/routing/app_router.dart';
import 'package:postfolio/core/widgets/common/app_icon.dart';

class MainShellScaffold extends HookConsumerWidget {
  const MainShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _goBranch(
    BuildContext context,
    int index,
    TabReselectNotifier reselectNotifier,
  ) {
    if (index == navigationShell.currentIndex) {
      // Scroll active tab to top and ensure we are at the branch root.
      reselectNotifier.notifyReselect(index);
      switch (index) {
        case 0:
          const DashboardRoute().go(context);
        case 1:
          const OneTimeDepositsRoute().go(context);
        case 2:
          const RecurringDepositsRoute().go(context);
        case 3:
          const CustomersRoute().go(context);
      }
    } else {
      AppHaptics.selection(context);
      navigationShell.goBranch(index);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reselectNotifier = useMemoized(TabReselectNotifier.new);
    useEffect(() => reselectNotifier.dispose, [reselectNotifier]);

    final whatsNewShown = useRef(false);
    final unseenEntries = ref.watch(whatsNewControllerProvider);
    useEffect(() {
      if (!whatsNewShown.value && unseenEntries.isNotEmpty) {
        whatsNewShown.value = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!context.mounted) return;
          await WhatsNewSheet.show(context, entries: unseenEntries);
          await ref.read(whatsNewControllerProvider.notifier).markSeen();
        });
      }
      return null;
    }, [unseenEntries]);

    final updateChecked = useRef(false);
    useEffect(() {
      if (!updateChecked.value && unseenEntries.isEmpty) {
        updateChecked.value = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          ref
              .read(appUpdateControllerProvider.notifier)
              .checkForUpdate()
              .ignore();
        });
      }
      return null;
    }, [unseenEntries.isEmpty]);

    // Mount the Contacts Sync controller and consume any cold-start Contact-card deep link.
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref
            .read(contactsSyncControllerProvider.notifier)
            .consumeInitialContactAction()
            .ignore();
      });
      return null;
    }, const []);

    // Accounts two or more months behind, from the one-row-per-account summary cache.
    final arrears = ref.watch(
      globalAgentFloatProvider.select((float) => float.arrearsAccounts),
    );

    final destinations = [
      AppDestination(
        icon: HugeIcons.strokeRoundedDashboardSquare01,
        label: t.nav.dashboard,
      ),
      AppDestination(
        icon: HugeIcons.strokeRoundedMoneyReceiveSquare,
        label: t.nav.oneTimeDeposits,
      ),
      AppDestination(
        icon: HugeIcons.strokeRoundedTransaction,
        label: t.nav.recurringDeposits,
        badgeCount: arrears > 0 ? arrears : null,
        badgeSemanticLabel: arrears > 0
            ? t.nav.recurringDepositsInArrears(n: arrears)
            : null,
      ),
      AppDestination(
        icon: HugeIcons.strokeRoundedUserMultiple,
        label: t.nav.customers,
      ),
    ];

    final navMode = WindowLayout.navigationModeOf(context);
    final useRail = navMode != ShellNavigationMode.bottomBar;

    return TabScrollScope(
      notifier: reselectNotifier,
      child: useRail
          ? Scaffold(
              body: Row(
                children: [
                  AppNavigationRail(
                    destinations: destinations,
                    selectedIndex: navigationShell.currentIndex,
                    mode: navMode,
                    onSelected: (index) =>
                        _goBranch(context, index, reselectNotifier),
                    trailingBuilder: (context, isExpanded) =>
                        _RailFooter(isExpanded: isExpanded),
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        ShellLayoutScope(hasRail: true, child: navigationShell),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Padding(
                            padding: EdgeInsets.only(
                              bottom: MediaQuery.viewPaddingOf(context).bottom,
                            ),
                            child: const AppUpdateBanner(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          : Scaffold(
              body: Stack(
                children: [
                  ShellLayoutScope(
                    hasRail: false,
                    trailingAction: const AgentAvatarButton(),
                    child: navigationShell,
                  ),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: AppUpdateBanner(),
                  ),
                ],
              ),
              bottomNavigationBar: AppNavigationBar(
                destinations: destinations,
                selectedIndex: navigationShell.currentIndex,
                onSelected: (index) =>
                    _goBranch(context, index, reselectNotifier),
              ),
            ),
    );
  }
}

class _RailFooter extends StatelessWidget {
  const _RailFooter({required this.isExpanded});

  final bool isExpanded;

  /// Minimum inner rail width before expanded labeled footer rows fade in
  /// without overflowing during the `96dp -> 224dp` transition.
  static const double _minExpandedContentWidth = 148.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final showExpandedRows =
            isExpanded && constraints.maxWidth >= _minExpandedContentWidth;

        final compactFooter = Padding(
          key: const ValueKey('rail_footer_compact'),
          padding: const EdgeInsets.only(bottom: AppDimensions.paddingLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const ValueKey('rail_settings_button'),
                tooltip: t.settings.title,
                icon: const AppIcon(
                  HugeIcons.strokeRoundedSettings01,
                  size: AppDimensions.iconMd,
                ),
                onPressed: () => const SettingsRoute().push(context),
              ),
              AppSpacings.gapSm,
              const AgentAvatarButton(),
            ],
          ),
        );

        const expandedInnerWidth =
            AppDimensions.railExpandedWidth - (2 * AppDimensions.paddingMd);
        final expandedFooter = SingleChildScrollView(
          key: const ValueKey('rail_footer_expanded'),
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: SizedBox(
            width: expandedInnerWidth,
            child: Padding(
              padding: const EdgeInsets.only(
                top: AppDimensions.paddingSm,
                bottom: AppDimensions.paddingLg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Tooltip(
                    message: t.settings.title,
                    child: Material(
                      color: Colors.transparent,
                      shape: AppShapes.pill,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const ValueKey('rail_settings_button'),
                        onTap: () => const SettingsRoute().push(context),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: AppDimensions.minTapTarget,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppDimensions.paddingMd,
                            ),
                            child: Row(
                              children: [
                                AppIcon(
                                  HugeIcons.strokeRoundedSettings01,
                                  size: AppDimensions.iconMd,
                                  color: scheme.onSurfaceVariant,
                                ),
                                AppSpacings.gapMd,
                                Expanded(
                                  child: Text(
                                    t.settings.title,
                                    style: AppTypography.emphasizedOf(context)
                                        .labelLarge
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  AppSpacings.gapXs,
                  const AgentAvatarButton(showLabel: true),
                ],
              ),
            ),
          ),
        );

        return AnimatedSwitcher(
          duration: disableAnimations
              ? Duration.zero
              : AppMotion.effectsDuration,
          switchInCurve: AppMotion.effectsCurve,
          switchOutCurve: AppMotion.effectsFastCurve,
          child: showExpandedRows ? expandedFooter : compactFooter,
        );
      },
    );
  }
}
