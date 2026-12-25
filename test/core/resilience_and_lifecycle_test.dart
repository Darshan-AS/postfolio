import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/bootstrap/launch_failure_app.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/enums/start_tab.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:postfolio/core/extensions/double_extension.dart';
import 'package:postfolio/core/extensions/string_extension.dart';
import 'package:postfolio/core/providers/theme_provider.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/common/app_resume_listener.dart';
import 'package:postfolio/core/widgets/feedback/app_friendly_error_view.dart';
import 'package:postfolio/core/widgets/layout/detail_components.dart';
import 'package:postfolio/features/customers/domain/customer_search_criteria.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.en);
  });

  group('LaunchFailureApp', () {
    testWidgets(
      'renders friendly copy, invokes onRetry, and copies on long press',
      (tester) async {
        var retried = false;
        String? copiedText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText = (call.arguments as Map)['text'] as String?;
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

        await tester.pumpWidget(
          LaunchFailureApp(
            error: StateError('init boom'),
            stackTrace: StackTrace.current,
            onRetry: () => retried = true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Postfolio could not start'), findsOneWidget);
        await tester.tap(find.text('Try again'));
        await tester.pump();
        expect(retried, isTrue);

        await tester.longPress(find.byType(GestureDetector).first);
        await tester.pump();
        expect(copiedText, contains('init boom'));

        // Dispose cleanly before the copy timer fires.
        await tester.pump(const Duration(seconds: 3));
      },
    );
  });

  group('AppFriendlyErrorView', () {
    testWidgets(
      'renders full layout on large constraints and copies on long press',
      (tester) async {
        String? copiedText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText = (call.arguments as Map)['text'] as String?;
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

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: AppFriendlyErrorView(
              details: FlutterErrorDetails(
                exception: Exception('widget crash'),
                stack: StackTrace.current,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Something went wrong'), findsOneWidget);
        expect(find.byIcon(Icons.priority_high_rounded), findsOneWidget);

        await tester.longPress(find.byType(AppFriendlyErrorView));
        await tester.pumpAndSettle();
        expect(copiedText, contains('widget crash'));
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);

        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.priority_high_rounded), findsOneWidget);
      },
    );

    testWidgets('renders compact badge inside constrained small slot', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: SizedBox(
              width: 120,
              height: 120,
              child: AppFriendlyErrorView(
                details: FlutterErrorDetails(
                  exception: Exception('tiny slot crash'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Something went wrong'), findsNothing);
      expect(find.byIcon(Icons.priority_high_rounded), findsOneWidget);
    });
  });

  group('AppResumeListener', () {
    testWidgets(
      'ignores inactive-only transitions and short trips; fires after minAwayDuration',
      (tester) async {
        var now = DateTime(2026, 11, 29, 10, 0);
        var resumeCalls = 0;

        await tester.pumpWidget(
          AppResumeListener(
            minAwayDuration: const Duration(minutes: 5),
            now: () => now,
            onResume: () => resumeCalls++,
            child: const SizedBox.shrink(),
          ),
        );

        // Notification shade: inactive -> resumed without hidden.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        expect(resumeCalls, 0);

        // Quick 30-second background trip (valid Flutter lifecycle sequence).
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        now = now.add(const Duration(seconds: 30));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        expect(resumeCalls, 0);

        // 10-minute background trip triggers quiet refresh once.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        now = now.add(const Duration(minutes: 10));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        expect(resumeCalls, 1);
      },
    );
  });

  group('StorageService.clearUserData', () {
    test(
      'clears user sort/filter keys while preserving device settings',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = StorageService(prefs);

        await storage.setThemeMode(AppThemeMode.dark);
        await storage.setUseDynamicColor(false);
        await storage.setHapticsEnabled(false);
        await storage.setMaskSensitiveIds(true);
        await storage.setStartTab(AppStartTab.monthlyHub);
        await storage.setCustomerSortField(CustomerSortField.name);
        await storage.setCustomerSortDirection(SortDirection.desc);

        await storage.clearUserData();

        expect(storage.getThemeMode(), AppThemeMode.dark);
        expect(storage.getUseDynamicColor(), isFalse);
        expect(storage.getHapticsEnabled(), isFalse);
        expect(storage.getMaskSensitiveIds(), isTrue);
        expect(storage.getStartTab(), AppStartTab.monthlyHub);
        expect(storage.getCustomerSortField(CustomerSortField.values), isNull);
        expect(storage.getCustomerSortDirection(), isNull);
      },
    );
  });

  group('Display guards and formatting helpers', () {
    test(
      'NullableStringDisplayX rejects null, empty, whitespace, and literal null',
      () {
        const String? nullStr = null;
        expect(nullStr.isUsable, isFalse);
        expect(''.isUsable, isFalse);
        expect('   '.isUsable, isFalse);
        expect('null'.isUsable, isFalse);
        expect(' NULL '.isUsable, isFalse);
        expect('Bruce'.isUsable, isTrue);

        expect('null'.orPlaceholder(), '-');
        expect('  Bruce  '.orPlaceholder(), 'Bruce');
        expect('null'.usableOrNull, isNull);
      },
    );

    testWidgets('DetailItem hides literal "null" when hideIfNull is true', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Column(
              children: [
                DetailItem(label: 'Hidden', value: 'null', hideIfNull: true),
                DetailItem(label: 'Fallback', value: 'null', hideIfNull: false),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Hidden'), findsNothing);
      expect(find.text('Fallback'), findsOneWidget);
      expect(find.text(t.common.notProvided), findsOneWidget);
    });

    test('toRelativeOrAppFormat formats Today, Yesterday, and older dates', () {
      final now = DateTime(2026, 11, 29, 14, 30);
      expect(DateTime(2026, 11, 29, 9, 0).toRelativeOrAppFormat(now), 'Today');
      expect(
        DateTime(2026, 11, 28, 22, 0).toRelativeOrAppFormat(now),
        'Yesterday',
      );
      expect(
        DateTime(2026, 11, 20).toRelativeOrAppFormat(now),
        DateTime(2026, 11, 20).toAppFormat(),
      );
    });

    test('toIndianCount formats integers with Indian grouping', () {
      expect(42.toIndianCount(), '42');
      expect(1234.toIndianCount(), '1,234');
      expect(123456.toIndianCount(), '1,23,456');
    });

    test(
      'AppTheme wires brand-matched textSelectionTheme across all 4 themes',
      () {
        for (final theme in [
          AppTheme.lightTheme,
          AppTheme.darkTheme,
          AppTheme.accessibleLightTheme,
          AppTheme.accessibleDarkTheme,
        ]) {
          expect(
            theme.textSelectionTheme.cursorColor,
            theme.colorScheme.primary,
          );
          expect(
            theme.textSelectionTheme.selectionHandleColor,
            theme.colorScheme.primary,
          );
          expect(theme.textSelectionTheme.selectionColor, isNotNull);
        }
      },
    );
  });
}
