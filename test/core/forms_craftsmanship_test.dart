import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/feedback/app_adaptive_sheet.dart';
import 'package:postfolio/core/widgets/forms/app_clipboard_suggestion.dart';
import 'package:postfolio/core/widgets/forms/app_form_fields.dart';
import 'package:postfolio/core/widgets/forms/app_input_formatters.dart';
import 'package:postfolio/core/widgets/forms/app_search_bar.dart';
import 'package:postfolio/i18n/strings.g.dart';

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.en);
  });

  group('IndianPhoneInputFormatter', () {
    const formatter = IndianPhoneInputFormatter();

    TextEditingValue apply(String oldText, String newText, {int? cursor}) {
      return formatter.formatEditUpdate(
        TextEditingValue(text: oldText),
        TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: cursor ?? newText.length),
        ),
      );
    }

    test('formats typed 10 digits as XXXXX XXXXX and preserves cursor', () {
      expect(apply('', '98765').text, '98765');
      final res = apply('98765', '9876543210');
      expect(res.text, '98765 43210');
      expect(res.selection.baseOffset, 11);
    });

    test('strips pasted +91, 91, and leading 0 prefixes cleanly', () {
      expect(apply('', '+91 98765 43210').text, '98765 43210');
      expect(apply('', '919876543210').text, '98765 43210');
      expect(apply('', '09876543210').text, '98765 43210');
      expect(apply('', '9876543210999').text, '98765 43210');
    });
  });

  group('AadhaarInputFormatter', () {
    const formatter = AadhaarInputFormatter();

    test('formats 12 digits as XXXX XXXX XXXX and caps at 12 digits', () {
      final res = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: '12345678901234',
          selection: TextSelection.collapsed(offset: 14),
        ),
      );
      expect(res.text, '1234 5678 9012');
      expect(res.selection.baseOffset, 14);
    });
  });

  group('NameInputFormatters & PanInputFormatters', () {
    TextEditingValue runAll(List<TextInputFormatter> list, String input) {
      var val = TextEditingValue(
        text: input,
        selection: TextSelection.collapsed(offset: input.length),
      );
      for (final f in list) {
        val = f.formatEditUpdate(TextEditingValue.empty, val);
      }
      return val;
    }

    test(
      'NameInputFormatters blocks digits, leading spaces, double spaces; keeps Unicode/dots/apostrophes',
      () {
        expect(
          runAll(NameInputFormatters.list, 'K. S. O\'Brien-Rao').text,
          "K. S. O'Brien-Rao",
        );
        expect(runAll(NameInputFormatters.list, 'Ramesh123').text, 'Ramesh');
        expect(runAll(NameInputFormatters.list, '   Ramesh').text, 'Ramesh');
        expect(
          runAll(NameInputFormatters.list, 'Ramesh  Rao').text,
          'Ramesh Rao',
        );
      },
    );

    test(
      'PanInputFormatters uppercases, strips punctuation, and caps at 10 chars',
      () {
        expect(
          runAll(PanInputFormatters.list, 'abcde-1234f99').text,
          'ABCDE1234F',
        );
      },
    );
  });

  group('MaxNumericInputFormatter', () {
    test('blocks values exceeding max or decimal precision', () {
      const pct = MaxNumericInputFormatter(max: 100, maxDecimals: 2);
      const oldVal = TextEditingValue(text: '99');
      expect(
        pct.formatEditUpdate(oldVal, const TextEditingValue(text: '100')).text,
        '100',
      );
      expect(
        pct
            .formatEditUpdate(oldVal, const TextEditingValue(text: '100.01'))
            .text,
        '99',
      );
      expect(
        pct
            .formatEditUpdate(oldVal, const TextEditingValue(text: '12.345'))
            .text,
        '99',
      );

      const months = MaxNumericInputFormatter(max: 11, maxDecimals: 0);
      expect(
        months
            .formatEditUpdate(
              const TextEditingValue(text: '1'),
              const TextEditingValue(text: '12'),
            )
            .text,
        '1',
      );
    });
  });

  group('AppClipboardSuggestion', () {
    testWidgets(
      'shows chip on focus when clipboard matches predicate and applies on tap',
      (tester) async {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.getData') {
              return <String, dynamic>{'text': 'abcde1234f'};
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

        final controller = TextEditingController();
        final focusNode = FocusNode();
        addTearDown(controller.dispose);
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Column(
                children: [
                  AppTextField(
                    controller: controller,
                    focusNode: focusNode,
                    labelText: 'PAN',
                  ),
                  AppClipboardSuggestion(
                    focusNode: focusNode,
                    controller: controller,
                    predicate: (s) =>
                        RegExp(r'^[A-Za-z]{5}[0-9]{4}[A-Za-z]$').hasMatch(s),
                    transform: (s) => s.toUpperCase(),
                    onApply: (v) => controller.text = v,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(ActionChip), findsNothing);
        focusNode.requestFocus();
        await tester.pumpAndSettle();

        expect(find.byType(ActionChip), findsOneWidget);
        expect(
          find.text(t.common.pasteSuggestion(value: 'ABCDE1234F')),
          findsOneWidget,
        );

        await tester.tap(find.byType(ActionChip));
        await tester.pumpAndSettle();
        expect(controller.text, 'ABCDE1234F');
        expect(find.byType(ActionChip), findsNothing);
      },
    );
  });

  group('AppSearchBar debounce deduplication', () {
    testWidgets('does not re-emit when only trailing spaces change', (
      tester,
    ) async {
      final emissions = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: AppSearchBar(hintText: 'Search', onChanged: emissions.add),
          ),
        ),
      );

      await tester.enterText(find.byType(SearchBar), 'clark');
      await tester.pump(const Duration(milliseconds: 350));
      expect(emissions, ['clark']);

      await tester.enterText(find.byType(SearchBar), 'clark   ');
      await tester.pump(const Duration(milliseconds: 350));
      expect(emissions, ['clark']);
    });
  });

  group('Unfocus before modal / picker', () {
    testWidgets('AppDateField and AppAdaptiveSheet unfocus active field', (
      tester,
    ) async {
      final focusNode = FocusNode();
      final dateController = TextEditingController();
      addTearDown(focusNode.dispose);
      addTearDown(dateController.dispose);
      var tappedDate = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  AppTextField(focusNode: focusNode, labelText: 'Name'),
                  AppDateField(
                    controller: dateController,
                    labelText: 'Date',
                    onTap: () => tappedDate = true,
                  ),
                  FilledButton(
                    onPressed: () => AppAdaptiveSheet.show<void>(
                      context,
                      builder: (_) => const SizedBox(height: 100),
                    ),
                    child: const Text('Open sheet'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);

      await tester.tap(find.byType(AppDateField));
      await tester.pump();
      expect(tappedDate, isTrue);
      expect(focusNode.hasFocus, isFalse);

      focusNode.requestFocus();
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);

      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();
      expect(focusNode.hasFocus, isFalse);
    });
  });
}
