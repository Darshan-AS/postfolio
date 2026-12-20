import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:postfolio/core/widgets/expressive/app_navigation.dart';
import 'package:postfolio/core/widgets/layout/shell_app_bar.dart';
import 'package:postfolio/core/widgets/layout/tab_scroll_scope.dart';
import 'package:postfolio/features/app_update/presentation/controllers/app_update_controller.dart';
import 'package:postfolio/features/app_update/presentation/widgets/app_update_banner.dart';
import 'package:postfolio/features/contacts_sync/presentation/controllers/contacts_sync_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/profile/presentation/widgets/agent_avatar.dart';
import 'package:postfolio/features/whats_new/presentation/controllers/whats_new_controller.dart';
import 'package:postfolio/features/whats_new/presentation/widgets/whats_new_sheet.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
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

    return TabScrollScope(
      notifier: reselectNotifier,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= AppDimensions.breakpointTablet) {
            // Tablet / Desktop layout: rail carries Settings + Avatar, so ShellAppBar omits it.
            return Scaffold(
              body: Row(
                children: [
                  AppNavigationRail(
                    destinations: destinations,
                    selectedIndex: navigationShell.currentIndex,
                    expandable:
                        constraints.maxWidth >=
                        AppDimensions.breakpointExpanded,
                    onSelected: (index) =>
                        _goBranch(context, index, reselectNotifier),
                    trailing: Padding(
                      padding: const EdgeInsets.only(
                        bottom: AppDimensions.paddingLg,
                      ),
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
                            onPressed: () =>
                                const SettingsRoute().push(context),
                          ),
                          AppSpacings.gapSm,
                          const AgentAvatarButton(),
                        ],
                      ),
                    ),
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
            );
          }

          // Mobile layout
          return Scaffold(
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
          );
        },
      ),
    );
  }
}
