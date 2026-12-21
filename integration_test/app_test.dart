import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:integration_test/integration_test.dart';
import 'package:postfolio/core/services/storage_service.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:postfolio/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('launches Postfolio in Demo Mode and renders top-level shell', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'demo_mode_enabled': true});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: TranslationProvider(child: const PostfolioApp()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(t.nav.dashboard), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
