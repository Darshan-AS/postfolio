import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/core/models/investment_projection.dart';
import 'package:postfolio/core/models/nominee.dart';
import 'package:postfolio/core/models/postal_scheme_terms.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/services/postal_rate_service.dart';
import 'package:postfolio/core/services/projection_calculator.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/widgets/feedback/app_feedback.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_schedule_factory.dart';
import 'package:postfolio/features/recurring_deposits/domain/recurring_deposit_model.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/recurring_deposits_controller.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_ledger_controller.dart';
import 'package:postfolio/i18n/strings.g.dart';
import 'package:number_to_indian_words/number_to_indian_words.dart';
import 'package:postfolio/core/extensions/date_time_extension.dart';
import 'package:currency_text_input_formatter/currency_text_input_formatter.dart';
import 'package:postfolio/core/constants/app_constants.dart';

class RecurringDepositFormState {
  final GlobalKey<FormState> formKey;
  final TextEditingController serialNoController;
  final TextEditingController accountNoController;
  final TextEditingController notesController;
  final TextEditingController installmentAmountController;
  final TextEditingController interestRateController;
  final TextEditingController startDateController;
  final TextEditingController initialPaidInstallmentsController;
  final TextEditingController openingReceivableController;
  final ValueNotifier<String?> selectedCustomerId;
  final ValueNotifier<RecurringSchemeType> selectedScheme;
  final ValueNotifier<int> selectedTermYears;
  final ValueNotifier<int> selectedTermMonths;
  final ValueNotifier<RecurringDepositStatus> selectedStatus;
  final ValueNotifier<DateTime> startDate;
  final ValueNotifier<List<Nominee>> nominees;
  final ValueNotifier<bool> isSaving;
  final InvestmentProjection projection;
  final String amountInWords;
  final String? initialPaidPreview;
  final CurrencyTextInputFormatter amountFormatter;
  final void Function(RecurringSchemeType scheme) onSchemeChanged;
  final void Function(DateTime pickedDate) onStartDateChanged;
  final VoidCallback save;
  final bool isUpdating;
  final bool isFinancialTermsLocked;

  /// True while the lock state is still being resolved (terms are treated as locked).
  final bool isFinancialTermsLockLoading;

  /// Extra installment-collecting months from `withDeposits` extensions on an existing RD.
  final int extraCollectingMonths;

  RecurringDepositFormState({
    required this.formKey,
    required this.serialNoController,
    required this.accountNoController,
    required this.notesController,
    required this.installmentAmountController,
    required this.interestRateController,
    required this.startDateController,
    required this.initialPaidInstallmentsController,
    required this.openingReceivableController,
    required this.selectedCustomerId,
    required this.selectedScheme,
    required this.selectedTermYears,
    required this.selectedTermMonths,
    required this.selectedStatus,
    required this.startDate,
    required this.nominees,
    required this.isSaving,
    required this.projection,
    required this.amountInWords,
    this.initialPaidPreview,
    required this.amountFormatter,
    required this.onSchemeChanged,
    required this.onStartDateChanged,
    required this.save,
    required this.isUpdating,
    required this.isFinancialTermsLocked,
    this.isFinancialTermsLockLoading = false,
    this.extraCollectingMonths = 0,
  });
}

RecurringDepositFormState useRecurringDepositForm({
  required BuildContext context,
  required WidgetRef ref,
  RecurringDeposit? deposit,
  String? initialCustomerId,
}) {
  final formKey = useMemoized(() => GlobalKey<FormState>());
  final isUpdating = deposit != null;
  final postalRateService = ref.watch(postalRateServiceProvider);

  final isLockedAsync = deposit != null
      ? ref.watch(rdIsFinancialTermsLockedProvider(deposit.id))
      : const AsyncValue<bool>.data(false);
  // Fail safe: until the ledger facts have loaded, treat the terms as locked so a
  // half-loaded form can never edit an account that already has activity.
  final isFinancialTermsLockLoading =
      isLockedAsync.isLoading && !isLockedAsync.hasValue;
  final isFinancialTermsLocked = switch (isLockedAsync) {
    AsyncData(:final value) => value,
    AsyncLoading(:final value?) => value,
    AsyncError() || AsyncLoading() => true,
  };

  final amountFormatter = useMemoized(
    () => CurrencyTextInputFormatter.currency(
      locale: AppConstants.defaultLocale,
      symbol: '',
      decimalDigits: 0,
    ),
  );

  final initialScheme =
      deposit?.schemeType ?? RecurringSchemeType.recurringDeposit;
  final initialStartDate = deposit?.startDate ?? ref.read(clockProvider)();
  final initialTerms = postalRateService.resolveRecurringSchemeTerms(
    schemeType: initialScheme,
    startDate: initialStartDate,
  );

  final serialNoController = useTextEditingController(text: deposit?.serialNo);
  final accountNoController = useTextEditingController(
    text: deposit?.accountNo,
  );
  final notesController = useTextEditingController(text: deposit?.notes);
  final installmentAmountController = useTextEditingController(
    text: deposit != null
        ? amountFormatter.formatDouble(deposit.installmentAmount)
        : '',
  );
  final interestRateController = useTextEditingController(
    text: (deposit?.interestRate ?? initialTerms.interestRate).toStringAsFixed(
      2,
    ),
  );
  final initialPaidInstallmentsController = useTextEditingController(
    text: deposit?.initialPaidInstallments.toString() ?? '0',
  );
  final openingReceivableController = useTextEditingController(
    text: deposit != null ? deposit.openingReceivable.toStringAsFixed(0) : '',
  );

  final selectedCustomerId = useState<String?>(
    deposit?.customerId ?? initialCustomerId,
  );
  final selectedScheme = useState<RecurringSchemeType>(initialScheme);
  final selectedTermYears = useState<int>(
    deposit?.termYears ?? initialTerms.termYears,
  );
  final selectedTermMonths = useState<int>(
    deposit?.termMonths ?? initialTerms.termMonths,
  );
  final selectedStatus = useState<RecurringDepositStatus>(
    deposit?.status ?? RecurringDepositStatus.active,
  );
  final startDate = useState<DateTime>(initialStartDate);
  final nominees = useState<List<Nominee>>(deposit?.nominees.toList() ?? []);

  final isSaving = useState(false);

  final startDateController = useTextEditingController(
    text: startDate.value.toAppFormat(),
  );

  // Live Projection Calculation
  useListenable(installmentAmountController);
  useListenable(interestRateController);
  useListenable(initialPaidInstallmentsController);

  final extensions = deposit?.extensions ?? const [];
  final extraCollectingMonths = RecurringDeposit.collectingExtensionMonths(
    extensions,
  );

  final initialPaidPreview = useMemoized(
    () => RDScheduleFactory.formatOnboardingPreview(
      startDate: startDate.value,
      totalMonths:
          selectedTermYears.value * 12 +
          selectedTermMonths.value +
          extraCollectingMonths,
      rawPaidCount: initialPaidInstallmentsController.text,
    ),
    [
      startDate.value,
      selectedTermYears.value,
      selectedTermMonths.value,
      extraCollectingMonths,
      initialPaidInstallmentsController.text,
    ],
  );

  final amountInWords = useMemoized(() {
    if (installmentAmountController.text.trim().isEmpty) return '';

    final cleaned = installmentAmountController.text.replaceAll(
      RegExp(r'[^0-9.]'),
      '',
    );
    final number =
        int.tryParse(cleaned) ?? amountFormatter.getUnformattedValue().toInt();
    if (number > 0) {
      final words = NumToWords.convertNumberToIndianWords(number);
      return words;
    }
    return '';
  }, [installmentAmountController.text]);

  final cleanedInstallmentStr = installmentAmountController.text.replaceAll(
    RegExp(r'[^0-9.]'),
    '',
  );
  final currentInstallment =
      double.tryParse(cleanedInstallmentStr) ??
      amountFormatter.getUnformattedValue().toDouble();
  final currentRate =
      double.tryParse(interestRateController.text.trim()) ?? 0.0;

  final projection = useMemoized(
    () {
      return ProjectionCalculator.calculateRD(
        monthlyInstallment: currentInstallment,
        interestRate: currentRate,
        startDate: startDate.value,
        termYears: selectedTermYears.value,
        termMonths: selectedTermMonths.value,
        extensions: extensions,
      );
    },
    [
      currentInstallment,
      currentRate,
      startDate.value,
      selectedTermYears.value,
      selectedTermMonths.value,
      extensions,
    ],
  );

  void syncTermsFromSchedule({
    required RecurringSchemeType scheme,
    required DateTime date,
  }) {
    final PostalSchemeTerms terms = postalRateService
        .resolveRecurringSchemeTerms(schemeType: scheme, startDate: date);
    interestRateController.text = terms.interestRate.toStringAsFixed(2);
    selectedTermYears.value = terms.termYears;
    selectedTermMonths.value = terms.termMonths;
  }

  void onSchemeChanged(RecurringSchemeType scheme) {
    selectedScheme.value = scheme;
    syncTermsFromSchedule(scheme: scheme, date: startDate.value);
  }

  void onStartDateChanged(DateTime pickedDate) {
    startDate.value = pickedDate;
    startDateController.text = pickedDate.toAppFormat();
    syncTermsFromSchedule(scheme: selectedScheme.value, date: pickedDate);
  }

  Future<void> save() async {
    if (formKey.currentState!.validate()) {
      if (selectedCustomerId.value == null) {
        AppFeedback.showError(
          context,
          t.recurringDeposits.selectCustomerPrompt,
        );
        return;
      }

      final cleanedAmountStr = installmentAmountController.text.replaceAll(
        RegExp(r'[^0-9.]'),
        '',
      );
      final installmentAmountVal = cleanedAmountStr.isNotEmpty
          ? cleanedAmountStr
          : amountFormatter.getUnformattedValue().toString();

      final isClosed = selectedStatus.value == RecurringDepositStatus.closed;
      final isActive = selectedStatus.value == RecurringDepositStatus.active;
      isSaving.value = true;
      final result = await ref
          .read(recurringDepositsControllerProvider.notifier)
          .saveRecurringDeposit(
            id: deposit?.id,
            serialNo: serialNoController.text,
            accountNo: accountNoController.text,
            installmentAmount: installmentAmountVal,
            termYears: selectedTermYears.value,
            termMonths: selectedTermMonths.value,
            interestRate: interestRateController.text,
            customerId: selectedCustomerId.value ?? '',
            schemeType: selectedScheme.value,
            status: selectedStatus.value,
            discontinuedAt: isActive ? null : deposit?.discontinuedAt,
            closedAt: isClosed ? deposit?.closedAt : null,
            closureReason: isClosed ? deposit?.closureReason : null,
            closureNotes: isClosed ? deposit?.closureNotes : null,
            notes: notesController.text,
            startDate: startDate.value,
            nominees: nominees.value,
            initialPaidInstallments: initialPaidInstallmentsController.text,
            openingReceivable: openingReceivableController.text,
          );

      if (!context.mounted) return;
      isSaving.value = false;

      switch (result) {
        case Success():
          context.pop();
        case Failure(error: final err):
          AppFeedback.showError(
            context,
            t.recurringDeposits.failedToSaveDeposit(error: err.toString()),
          );
      }
    }
  }

  return RecurringDepositFormState(
    formKey: formKey,
    serialNoController: serialNoController,
    accountNoController: accountNoController,
    notesController: notesController,
    installmentAmountController: installmentAmountController,
    interestRateController: interestRateController,
    startDateController: startDateController,
    initialPaidInstallmentsController: initialPaidInstallmentsController,
    openingReceivableController: openingReceivableController,
    selectedCustomerId: selectedCustomerId,
    selectedScheme: selectedScheme,
    selectedTermYears: selectedTermYears,
    selectedTermMonths: selectedTermMonths,
    selectedStatus: selectedStatus,
    startDate: startDate,
    nominees: nominees,
    isSaving: isSaving,
    projection: projection,
    amountInWords: amountInWords,
    initialPaidPreview: initialPaidPreview,
    amountFormatter: amountFormatter,
    onSchemeChanged: onSchemeChanged,
    onStartDateChanged: onStartDateChanged,
    save: save,
    isUpdating: isUpdating,
    isFinancialTermsLocked: isFinancialTermsLocked,
    isFinancialTermsLockLoading: isFinancialTermsLockLoading,
    extraCollectingMonths: extraCollectingMonths,
  );
}
