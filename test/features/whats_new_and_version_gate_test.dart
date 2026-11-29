import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/constants/app_info.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/features/app_version/data/app_version_repository.dart';
import 'package:postfolio/features/app_version/domain/app_release_config.dart';
import 'package:postfolio/features/app_version/domain/app_version_status.dart';
import 'package:postfolio/features/app_version/presentation/widgets/app_version_gate.dart';
import 'package:postfolio/features/settings/presentation/screens/settings_screen.dart';
import 'package:postfolio/features/whats_new/data/changelog_entries.dart';
import 'package:postfolio/features/whats_new/domain/changelog_entry.dart';
import 'package:postfolio/features/whats_new/presentation/controllers/whats_new_controller.dart';
import 'package:postfolio/features/whats_new/presentation/widgets/whats_new_sheet.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailingEmailIntentService extends IntentService {
  final List<String> launchedUrls = <String>[];

  @override
  Future<bool> launchSupportEmail({
    required String to,
    required String subject,
    String? body,
  }) async => false;

  @override
  Future<void> launchExternalUrl(String url) async {
    launchedUrls.add(url);
  }
}

void main() {
  tearDown(AppFeedback.clearAll);

  group('unseenChangelogEntries', () {
    const entries = [
      ChangelogEntry(
        version: '3.0.0',
        title: 'Three',
        date: 'Nov 2026',
        highlights: ['H3'],
      ),
      ChangelogEntry(
        version: '2.5.0',
        title: 'Two Five',
        date: 'Oct 2026',
        highlights: ['H2.5'],
      ),
      ChangelogEntry(
        version: '2.4.0',
        title: 'Two Four',
        date: 'Sep 2026',
        highlights: ['H2.4'],
      ),
    ];

    test('skips fresh installs when lastSeenVersion is null or empty', () {
      expect(
        unseenChangelogEntries(
          currentVersion: '3.0.0',
          lastSeenVersion: null,
          entries: entries,
        ),
        isEmpty,
      );
      expect(
        unseenChangelogEntries(
          currentVersion: '3.0.0',
          lastSeenVersion: '   ',
          entries: entries,
        ),
        isEmpty,
      );
    });

    test(
      'returns strictly newer entries up to currentVersion newest-first',
      () {
        final unseen = unseenChangelogEntries(
          currentVersion: '3.0.0',
          lastSeenVersion: '2.4.0',
          entries: entries,
        );
        expect(unseen.map((e) => e.version).toList(), ['3.0.0', '2.5.0']);
      },
    );

    test('returns empty when currentVersion <= lastSeenVersion or invalid', () {
      expect(
        unseenChangelogEntries(
          currentVersion: '3.0.0',
          lastSeenVersion: '3.0.0',
          entries: entries,
        ),
        isEmpty,
      );
      expect(
        unseenChangelogEntries(
          currentVersion: 'not-semver',
          lastSeenVersion: '2.4.0',
          entries: entries,
        ),
        isEmpty,
      );
    });
  });

  group('evaluateAppVersionStatus', () {
    test('fails open to UpToDate on null config or malformed semver', () {
      expect(evaluateAppVersionStatus(null, '3.0.0'), isA<UpToDate>());
      expect(
        evaluateAppVersionStatus(
          const AppReleaseConfig(
            platform: 'android',
            minVersion: 'bad',
            latestVersion: '3.1.0',
          ),
          '3.0.0',
        ),
        isA<UpToDate>(),
      );
    });

    test('detects maintenance, force update, soft update, and up-to-date', () {
      expect(
        evaluateAppVersionStatus(
          const AppReleaseConfig(
            platform: 'android',
            minVersion: '1.0.0',
            latestVersion: '3.0.0',
            maintenanceMode: true,
            maintenanceMessage: 'Scheduled DB upgrade',
          ),
          '3.0.0',
        ),
        isA<UnderMaintenance>().having(
          (s) => s.message,
          'message',
          'Scheduled DB upgrade',
        ),
      );

      expect(
        evaluateAppVersionStatus(
          const AppReleaseConfig(
            platform: 'android',
            minVersion: '3.1.0',
            latestVersion: '3.2.0',
            storeUrl: 'https://example.com/store',
          ),
          '3.0.0',
        ),
        isA<ForceUpdateRequired>().having(
          (s) => s.minVersion,
          'minVersion',
          '3.1.0',
        ),
      );

      expect(
        evaluateAppVersionStatus(
          const AppReleaseConfig(
            platform: 'android',
            minVersion: '2.0.0',
            latestVersion: '3.1.0',
            storeUrl: 'https://example.com/store',
          ),
          '3.0.0',
        ),
        isA<SoftUpdateAvailable>().having(
          (s) => s.latestVersion,
          'latestVersion',
          '3.1.0',
        ),
      );

      expect(
        evaluateAppVersionStatus(
          const AppReleaseConfig(
            platform: 'android',
            minVersion: '2.0.0',
            latestVersion: '3.0.0',
          ),
          '3.0.0',
        ),
        isA<UpToDate>(),
      );
    });
  });

  group('AppVersionGate & SoftUpdateNotice widgets', () {
    testWidgets('passes child through when up to date', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appVersionRepositoryProvider.overrideWithValue(
              const FakeAppVersionRepository(
                config: AppReleaseConfig(
                  platform: 'android',
                  minVersion: '0.0.0',
                  latestVersion: '3.0.0',
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AppVersionGate(child: Scaffold(body: Text('Home'))),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('renders blocking screen on ForceUpdateRequired', (
      tester,
    ) async {
      final intent = _FailingEmailIntentService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            intentServiceProvider.overrideWithValue(intent),
            appVersionRepositoryProvider.overrideWithValue(
              const FakeAppVersionRepository(
                config: AppReleaseConfig(
                  platform: 'android',
                  minVersion: '9.0.0',
                  latestVersion: '9.1.0',
                  storeUrl: 'https://play.google.com/store',
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AppVersionGate(child: Scaffold(body: Text('Home'))),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsNothing);
      expect(find.text(t.appVersion.forceUpdateTitle), findsOneWidget);
      await tester.tap(find.text(t.appVersion.updateNow));
      await tester.pump();
      expect(intent.launchedUrls, ['https://play.google.com/store']);
    });

    testWidgets('renders blocking screen on UnderMaintenance', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appVersionRepositoryProvider.overrideWithValue(
              const FakeAppVersionRepository(
                config: AppReleaseConfig(
                  platform: 'android',
                  minVersion: '0.0.0',
                  latestVersion: '3.0.0',
                  maintenanceMode: true,
                  maintenanceMessage: 'Back shortly',
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AppVersionGate(child: Scaffold(body: Text('Home'))),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.appVersion.maintenanceTitle), findsOneWidget);
      expect(find.text('Back shortly'), findsOneWidget);
    });

    testWidgets('SoftUpdateNotice renders and dismisses cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appVersionRepositoryProvider.overrideWithValue(
              const FakeAppVersionRepository(
                config: AppReleaseConfig(
                  platform: 'android',
                  minVersion: '0.0.0',
                  latestVersion: '9.0.0',
                  storeUrl: 'https://play.google.com/store',
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: SoftUpdateNotice()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(t.appVersion.softUpdateTitle(version: '9.0.0')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip(t.common.close));
      await tester.pumpAndSettle();
      expect(
        find.text(t.appVersion.softUpdateTitle(version: '9.0.0')),
        findsNothing,
      );
    });
  });

  group('WhatsNewSheet & WhatsNewController', () {
    test(
      'controller skips fresh install and surfaces upgrade entries',
      () async {
        SharedPreferences.setMockInitialValues({});
        final freshPrefs = await SharedPreferences.getInstance();
        final freshContainer = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(freshPrefs)],
        );
        addTearDown(freshContainer.dispose);
        expect(freshContainer.read(whatsNewControllerProvider), isEmpty);

        SharedPreferences.setMockInitialValues({
          'last_seen_app_version': '2.4.0',
        });
        final upgradedPrefs = await SharedPreferences.getInstance();
        final upgradedContainer = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(upgradedPrefs),
          ],
        );
        addTearDown(upgradedContainer.dispose);
        expect(
          upgradedContainer
              .read(whatsNewControllerProvider)
              .map((e) => e.version),
          ['3.0.0'],
        );
        await upgradedContainer
            .read(whatsNewControllerProvider.notifier)
            .markSeen();
        expect(upgradedContainer.read(whatsNewControllerProvider), isEmpty);
        expect(
          upgradedPrefs.getString('last_seen_app_version'),
          AppInfo.version,
        );
      },
    );

    testWidgets('WhatsNewSheet renders highlights and closes on Got it', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () =>
                    WhatsNewSheet.show(context, entries: appChangelogEntries),
                child: const Text('Open Changelog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Changelog'));
      await tester.pumpAndSettle();

      expect(find.text(t.whatsNew.title), findsOneWidget);
      expect(
        find.text('v${appChangelogEntries.first.version}'),
        findsOneWidget,
      );
      await tester.tap(find.text(t.whatsNew.gotIt));
      await tester.pumpAndSettle();
      expect(find.text(t.whatsNew.title), findsNothing);
    });
  });

  group('Resilient support email fallback', () {
    testWidgets(
      'SettingsScreen shows copy-email snack when no mail client handles mailto',
      (tester) async {
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied =
                  (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              intentServiceProvider.overrideWithValue(
                _FailingEmailIntentService(),
              ),
              appVersionRepositoryProvider.overrideWithValue(
                const FakeAppVersionRepository(),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final contactRow = find.byKey(
          const ValueKey('settings_contact_support_row'),
        );
        await tester.ensureVisible(contactRow);
        await tester.pumpAndSettle();
        await tester.tap(contactRow);
        await tester.pumpAndSettle();

        expect(
          find.text(
            t.settings.supportEmailFallback(email: AppInfo.supportEmail),
          ),
          findsOneWidget,
        );
        await tester.tap(find.text(t.common.copy));
        await tester.pumpAndSettle();
        expect(copied, AppInfo.supportEmail);
      },
    );
  });
}
