import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/constants/app_info.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/providers/demo_mode_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_theme.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/features/app_update/data/app_update_service.dart';
import 'package:postfolio/features/app_update/domain/app_update_policy.dart';
import 'package:postfolio/features/app_update/presentation/controllers/app_update_controller.dart';
import 'package:postfolio/features/main_shell/presentation/screens/main_shell_scaffold.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_monthly_operations_controller.dart';
import 'package:postfolio/features/whats_new/data/changelog_entries.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAppUpdateService implements AppUpdateService {
  _FakeAppUpdateService({
    this.isSupported = true,
    this.snapshot,
    this.flexibleOutcome = PlayUpdateOutcome.success,
    this.checkCompleter,
  });

  @override
  bool isSupported;

  PlayUpdateSnapshot? snapshot;
  PlayUpdateOutcome flexibleOutcome;
  Completer<PlayUpdateSnapshot?>? checkCompleter;

  int checkCount = 0;
  int immediateCount = 0;
  int flexibleCount = 0;
  int completeCount = 0;

  @override
  Future<PlayUpdateSnapshot?> checkForUpdate() async {
    checkCount++;
    if (checkCompleter != null) {
      return checkCompleter!.future;
    }
    return snapshot;
  }

  @override
  Future<PlayUpdateOutcome> performImmediateUpdate() async {
    immediateCount++;
    return PlayUpdateOutcome.success;
  }

  @override
  Future<PlayUpdateOutcome> startFlexibleUpdate() async {
    flexibleCount++;
    return flexibleOutcome;
  }

  @override
  Future<bool> completeFlexibleUpdate() async {
    completeCount++;
    return true;
  }
}

void main() {
  tearDown(AppFeedback.clearAll);

  final now = DateTime(2026, 12, 5, 14, 0);

  group('decidePlayUpdate', () {
    test('returns completeFlexible when downloaded even inside cooldown', () {
      final action = decidePlayUpdate(
        snapshot: const PlayUpdateSnapshot(
          updateAvailable: false,
          immediateAllowed: false,
          flexibleAllowed: false,
          downloadedReadyToInstall: true,
        ),
        now: now,
        lastPromptedAt: now.subtract(const Duration(minutes: 5)),
      );
      expect(action, AppUpdateAction.completeFlexible);
    });

    test('returns resumeImmediate when an immediate update is in progress', () {
      final action = decidePlayUpdate(
        snapshot: const PlayUpdateSnapshot(
          updateAvailable: false,
          immediateAllowed: true,
          flexibleAllowed: false,
          developerTriggeredInProgress: true,
        ),
        now: now,
        lastPromptedAt: now.subtract(const Duration(minutes: 1)),
      );
      expect(action, AppUpdateAction.resumeImmediate);
    });

    test('returns none when no update is available', () {
      final action = decidePlayUpdate(
        snapshot: const PlayUpdateSnapshot(
          updateAvailable: false,
          immediateAllowed: true,
          flexibleAllowed: true,
          priority: 5,
        ),
        now: now,
      );
      expect(action, AppUpdateAction.none);
    });

    test(
      'returns startImmediate for high-priority updates ignoring cooldown',
      () {
        final action = decidePlayUpdate(
          snapshot: const PlayUpdateSnapshot(
            updateAvailable: true,
            immediateAllowed: true,
            flexibleAllowed: true,
            priority: kImmediateUpdatePriorityThreshold,
          ),
          now: now,
          lastPromptedAt: now.subtract(const Duration(hours: 1)),
        );
        expect(action, AppUpdateAction.startImmediate);
      },
    );

    test(
      'falls back to startFlexible if high-priority immediate disallowed',
      () {
        final action = decidePlayUpdate(
          snapshot: const PlayUpdateSnapshot(
            updateAvailable: true,
            immediateAllowed: false,
            flexibleAllowed: true,
            priority: 5,
          ),
          now: now,
        );
        expect(action, AppUpdateAction.startFlexible);
      },
    );

    test('throttles flexible prompts within cooldown', () {
      const snapshot = PlayUpdateSnapshot(
        updateAvailable: true,
        immediateAllowed: true,
        flexibleAllowed: true,
        priority: 2,
      );

      expect(
        decidePlayUpdate(
          snapshot: snapshot,
          now: now,
          lastPromptedAt: now.subtract(const Duration(hours: 23, minutes: 59)),
        ),
        AppUpdateAction.none,
      );

      expect(
        decidePlayUpdate(
          snapshot: snapshot,
          now: now,
          lastPromptedAt: now.subtract(const Duration(hours: 24)),
        ),
        AppUpdateAction.startFlexible,
      );
    });
  });

  group('GooglePlayAppUpdateService', () {
    test('defaults to unsupported in debug/test mode', () {
      expect(GooglePlayAppUpdateService().isSupported, isFalse);
    });

    test('short-circuits cleanly when unsupported', () async {
      var invoked = false;
      final service = GooglePlayAppUpdateService(
        isSupportedOverride: false,
        checkForUpdateFn: () async {
          invoked = true;
          throw StateError('Should not be called');
        },
        performImmediateUpdateFn: () async {
          invoked = true;
          return AppUpdateResult.success;
        },
        startFlexibleUpdateFn: () async {
          invoked = true;
          return AppUpdateResult.success;
        },
        completeFlexibleUpdateFn: () async {
          invoked = true;
        },
      );

      expect(service.isSupported, isFalse);
      expect(await service.checkForUpdate(), isNull);
      expect(await service.performImmediateUpdate(), PlayUpdateOutcome.failed);
      expect(await service.startFlexibleUpdate(), PlayUpdateOutcome.failed);
      expect(await service.completeFlexibleUpdate(), isFalse);
      expect(invoked, isFalse);
    });

    test('maps AppUpdateInfo and AppUpdateResult accurately', () async {
      final service = GooglePlayAppUpdateService(
        isSupportedOverride: true,
        checkForUpdateFn: () async => AppUpdateInfo(
          updateAvailability: UpdateAvailability.updateAvailable,
          immediateUpdateAllowed: true,
          immediateAllowedPreconditions: null,
          flexibleUpdateAllowed: true,
          flexibleAllowedPreconditions: null,
          availableVersionCode: 27,
          installStatus: InstallStatus.downloaded,
          packageName: 'dev.darshanas.postfolio',
          clientVersionStalenessDays: 2,
          updatePriority: 4,
        ),
        performImmediateUpdateFn: () async => AppUpdateResult.userDeniedUpdate,
        startFlexibleUpdateFn: () async => AppUpdateResult.success,
        completeFlexibleUpdateFn: () async {},
      );

      final snapshot = await service.checkForUpdate();
      expect(
        snapshot,
        const PlayUpdateSnapshot(
          updateAvailable: true,
          immediateAllowed: true,
          flexibleAllowed: true,
          priority: 4,
          availableVersionCode: 27,
          downloadedReadyToInstall: true,
          developerTriggeredInProgress: false,
        ),
      );
      expect(
        await service.performImmediateUpdate(),
        PlayUpdateOutcome.userDenied,
      );
      expect(await service.startFlexibleUpdate(), PlayUpdateOutcome.success);
      expect(await service.completeFlexibleUpdate(), isTrue);
    });

    test('swallows platform exceptions silently', () async {
      final service = GooglePlayAppUpdateService(
        isSupportedOverride: true,
        checkForUpdateFn: () async =>
            throw PlatformException(code: 'ERROR_INSTALL_NOT_ALLOWED'),
        performImmediateUpdateFn: () async =>
            throw PlatformException(code: 'FAILED'),
        startFlexibleUpdateFn: () async => AppUpdateResult.inAppUpdateFailed,
        completeFlexibleUpdateFn: () async =>
            throw PlatformException(code: 'FAILED'),
      );

      expect(await service.checkForUpdate(), isNull);
      expect(await service.performImmediateUpdate(), PlayUpdateOutcome.failed);
      expect(await service.startFlexibleUpdate(), PlayUpdateOutcome.failed);
      expect(await service.completeFlexibleUpdate(), isFalse);
    });
  });

  group('AppUpdateController', () {
    Future<ProviderContainer> createContainer({
      required _FakeAppUpdateService service,
      Map<String, Object> initialPrefs = const {},
      bool demoMode = false,
      DateTime? currentTime,
    }) async {
      SharedPreferences.setMockInitialValues({
        ...initialPrefs,
        if (demoMode) 'demo_mode_enabled': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appUpdateServiceProvider.overrideWithValue(service),
          clockProvider.overrideWithValue(() => currentTime ?? now),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('skips checks when unsupported or in demo mode', () async {
      final unsupported = _FakeAppUpdateService(isSupported: false);
      final c1 = await createContainer(service: unsupported);
      await c1.read(appUpdateControllerProvider.notifier).checkForUpdate();
      expect(unsupported.checkCount, 0);

      final supported = _FakeAppUpdateService(isSupported: true);
      final c2 = await createContainer(service: supported, demoMode: true);
      expect(c2.read(demoModeProvider), isTrue);
      await c2.read(appUpdateControllerProvider.notifier).checkForUpdate();
      expect(supported.checkCount, 0);
    });

    test('deduplicates concurrent in-flight checks', () async {
      final completer = Completer<PlayUpdateSnapshot?>();
      final service = _FakeAppUpdateService(checkCompleter: completer);
      final container = await createContainer(service: service);

      final notifier = container.read(appUpdateControllerProvider.notifier);
      final first = notifier.checkForUpdate();
      final second = notifier.checkForUpdate();

      completer.complete(null);
      await Future.wait([first, second]);
      expect(service.checkCount, 1);
    });

    test(
      'starts flexible update, persists cooldown, surfaces readyToInstall, and completes',
      () async {
        final service = _FakeAppUpdateService(
          snapshot: const PlayUpdateSnapshot(
            updateAvailable: true,
            immediateAllowed: true,
            flexibleAllowed: true,
            priority: 2,
          ),
          flexibleOutcome: PlayUpdateOutcome.success,
        );
        final container = await createContainer(service: service);
        final notifier = container.read(appUpdateControllerProvider.notifier);

        await notifier.checkForUpdate();

        expect(service.flexibleCount, 1);
        expect(service.immediateCount, 0);
        expect(
          container.read(storageServiceProvider).getLastUpdatePromptedAt(),
          now,
        );
        expect(
          container.read(appUpdateControllerProvider),
          const AppUpdateState.readyToInstall(nonce: 1),
        );

        await notifier.completeUpdate();
        expect(service.completeCount, 1);
        expect(
          container.read(appUpdateControllerProvider),
          const AppUpdateState.idle(),
        );
      },
    );

    test(
      'respects cooldown after declined flexible update and stays idle',
      () async {
        final service = _FakeAppUpdateService(
          snapshot: const PlayUpdateSnapshot(
            updateAvailable: true,
            immediateAllowed: true,
            flexibleAllowed: true,
          ),
          flexibleOutcome: PlayUpdateOutcome.userDenied,
        );
        final container = await createContainer(service: service);
        final notifier = container.read(appUpdateControllerProvider.notifier);

        await notifier.checkForUpdate();
        expect(service.flexibleCount, 1);
        expect(
          container.read(appUpdateControllerProvider),
          const AppUpdateState.idle(),
        );

        // Second check within 24h cooldown does not re-prompt.
        await notifier.checkForUpdate();
        expect(service.checkCount, 2);
        expect(service.flexibleCount, 1);
      },
    );

    test(
      'does not burn cooldown when flexible update fails transiently',
      () async {
        final service = _FakeAppUpdateService(
          snapshot: const PlayUpdateSnapshot(
            updateAvailable: true,
            immediateAllowed: true,
            flexibleAllowed: true,
          ),
          flexibleOutcome: PlayUpdateOutcome.failed,
        );
        final container = await createContainer(service: service);
        final notifier = container.read(appUpdateControllerProvider.notifier);

        await notifier.checkForUpdate();
        expect(service.flexibleCount, 1);
        expect(
          container.read(storageServiceProvider).getLastUpdatePromptedAt(),
          isNull,
        );
        expect(
          container.read(appUpdateControllerProvider),
          const AppUpdateState.idle(),
        );

        // Next check retries instead of being silenced for 24h.
        service.flexibleOutcome = PlayUpdateOutcome.success;
        await notifier.checkForUpdate();
        expect(service.flexibleCount, 2);
        expect(
          container.read(appUpdateControllerProvider),
          const AppUpdateState.readyToInstall(nonce: 1),
        );
      },
    );

    test('resumes interrupted immediate update even inside cooldown', () async {
      final service = _FakeAppUpdateService(
        snapshot: const PlayUpdateSnapshot(
          updateAvailable: false,
          immediateAllowed: true,
          flexibleAllowed: false,
          developerTriggeredInProgress: true,
        ),
      );
      final container = await createContainer(
        service: service,
        initialPrefs: {
          'last_update_prompted_at_ms': now
              .subtract(const Duration(minutes: 5))
              .millisecondsSinceEpoch,
        },
      );

      await container
          .read(appUpdateControllerProvider.notifier)
          .checkForUpdate();

      expect(service.immediateCount, 1);
      expect(service.flexibleCount, 0);
    });

    test('runs immediate update for high-priority releases', () async {
      final service = _FakeAppUpdateService(
        snapshot: const PlayUpdateSnapshot(
          updateAvailable: true,
          immediateAllowed: true,
          flexibleAllowed: true,
          priority: 5,
        ),
      );
      final container = await createContainer(service: service);

      await container
          .read(appUpdateControllerProvider.notifier)
          .checkForUpdate();

      expect(service.immediateCount, 1);
      expect(service.flexibleCount, 0);
      expect(
        container.read(appUpdateControllerProvider),
        const AppUpdateState.idle(),
      );
    });

    test('increments readyToInstall nonce on re-detection', () async {
      final service = _FakeAppUpdateService(
        snapshot: const PlayUpdateSnapshot(
          updateAvailable: false,
          immediateAllowed: false,
          flexibleAllowed: false,
          downloadedReadyToInstall: true,
        ),
      );
      final container = await createContainer(service: service);
      final notifier = container.read(appUpdateControllerProvider.notifier);

      await notifier.checkForUpdate();
      expect(
        container.read(appUpdateControllerProvider),
        const AppUpdateState.readyToInstall(nonce: 1),
      );

      await notifier.checkForUpdate();
      expect(
        container.read(appUpdateControllerProvider),
        const AppUpdateState.readyToInstall(nonce: 2),
      );
    });
  });

  group('MainShellScaffold update integration', () {
    Future<void> pumpShell(
      WidgetTester tester, {
      required _FakeAppUpdateService service,
      required Map<String, Object> initialPrefs,
    }) async {
      SharedPreferences.setMockInitialValues(initialPrefs);
      final prefs = await SharedPreferences.getInstance();

      final router = GoRouter(
        initialLocation: '/dashboard',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) =>
                MainShellScaffold(navigationShell: shell),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/dashboard',
                    builder: (_, _) => const SizedBox.shrink(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/otd',
                    builder: (_, _) => const SizedBox.shrink(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/rd',
                    builder: (_, _) => const SizedBox.shrink(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/customers',
                    builder: (_, _) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appUpdateServiceProvider.overrideWithValue(service),
            clockProvider.overrideWithValue(() => now),
            globalAgentFloatProvider.overrideWithValue(
              const RDAgentFloatSummary(),
            ),
          ],
          child: TranslationProvider(
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: router,
              builder: (context, child) =>
                  AppExpressiveTheme(child: child ?? const SizedBox.shrink()),
            ),
          ),
        ),
      );
    }

    testWidgets(
      'checks for update on mount, displays docked banner, and completes on Restart',
      (tester) async {
        final service = _FakeAppUpdateService(
          snapshot: const PlayUpdateSnapshot(
            updateAvailable: true,
            immediateAllowed: true,
            flexibleAllowed: true,
            priority: 1,
          ),
          flexibleOutcome: PlayUpdateOutcome.success,
        );

        await pumpShell(
          tester,
          service: service,
          initialPrefs: {'last_seen_app_version': AppInfo.version},
        );
        await tester.pumpAndSettle();

        expect(service.checkCount, 1);
        expect(service.flexibleCount, 1);
        expect(find.byKey(const ValueKey('app_update_banner')), findsOneWidget);
        expect(find.text(t.appUpdate.readyToInstall), findsOneWidget);
        expect(find.text(t.appUpdate.restart), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('app_update_restart_button')),
        );
        await tester.pumpAndSettle();

        expect(service.completeCount, 1);
        expect(find.byKey(const ValueKey('app_update_banner')), findsNothing);
      },
    );

    testWidgets(
      'dismisses docked banner on Close tap and lays out cleanly at 2.0x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        final service = _FakeAppUpdateService(
          snapshot: const PlayUpdateSnapshot(
            updateAvailable: false,
            immediateAllowed: false,
            flexibleAllowed: false,
            downloadedReadyToInstall: true,
          ),
        );

        await pumpShell(
          tester,
          service: service,
          initialPrefs: {'last_seen_app_version': AppInfo.version},
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_update_banner')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.byKey(const ValueKey('app_update_dismiss_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('app_update_banner')), findsNothing);
      },
    );

    testWidgets('waits for What\'s New sheet before checking for updates', (
      tester,
    ) async {
      final service = _FakeAppUpdateService(
        snapshot: const PlayUpdateSnapshot(
          updateAvailable: true,
          immediateAllowed: true,
          flexibleAllowed: true,
        ),
      );

      await pumpShell(
        tester,
        service: service,
        initialPrefs: {'last_seen_app_version': appChangelogEntries[1].version},
      );
      await tester.pumpAndSettle();

      expect(find.text(t.whatsNew.title), findsOneWidget);
      expect(service.checkCount, 0);

      await tester.tap(find.text(t.whatsNew.gotIt));
      await tester.pumpAndSettle();

      expect(find.text(t.whatsNew.title), findsNothing);
      expect(service.checkCount, 1);
    });
  });
}
