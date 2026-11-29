import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/constants/app_info.dart';
import 'package:postfolio/core/services/intent_service.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/features/settings/presentation/screens/settings_screen.dart';
import 'package:postfolio/features/whats_new/data/changelog_entries.dart';
import 'package:postfolio/features/whats_new/domain/changelog_entry.dart';
import 'package:postfolio/features/whats_new/presentation/controllers/whats_new_controller.dart';
import 'package:postfolio/features/whats_new/presentation/widgets/whats_new_sheet.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailingEmailIntentService extends IntentService {
  @override
  Future<bool> launchSupportEmail({
    required String to,
    required String subject,
    String? body,
  }) async => false;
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

  group('appChangelogEntries release contract', () {
    test('latest entry matches AppInfo.version and is Play Store ready', () {
      expect(appChangelogEntries, isNotEmpty);
      final latest = appChangelogEntries.first;
      expect(latest.version, AppInfo.version);

      final playNotes = latest.toPlayStoreNotes().trim();
      expect(playNotes, isNotEmpty);
      expect(
        playNotes.length,
        lessThanOrEqualTo(ChangelogEntry.playStoreWhatsNewMaxLength),
      );
      expect(playNotes, isNot(contains('**')));
      expect(playNotes, isNot(contains('###')));
      expect(playNotes, isNot(contains('`')));
    });

    test('entries are valid SemVer, unique, and strictly newest-first', () {
      final seen = <Version>{};
      Version? previous;
      for (final entry in appChangelogEntries) {
        final parsed = Version.parse(entry.version);
        expect(seen.add(parsed), isTrue, reason: 'Duplicate ${entry.version}');
        expect(entry.title.trim(), isNotEmpty);
        expect(entry.date.trim(), isNotEmpty);
        expect(entry.highlights, isNotEmpty);
        if (previous != null) {
          expect(
            parsed < previous,
            isTrue,
            reason: '${entry.version} must be older than $previous',
          );
        }
        previous = parsed;
      }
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
          'last_seen_app_version': appChangelogEntries[1].version,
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
          [AppInfo.version],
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
