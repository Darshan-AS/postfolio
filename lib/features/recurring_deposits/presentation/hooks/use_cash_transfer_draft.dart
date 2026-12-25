import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:postfolio/core/providers/clock_provider.dart';
import 'package:postfolio/core/utils/date_only_converter.dart';
import 'package:postfolio/core/utils/money.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/features/recurring_deposits/domain/agent_cash_transfer_model.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_custody_bucket.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_custody_summary.dart';
import 'package:postfolio/features/recurring_deposits/presentation/controllers/rd_custody_controller.dart';
import 'package:uuid/uuid.dart';

/// Everything the "Transfer funds" sheet needs. The sheet is a purely declarative layout
/// over this draft object; idempotent retry IDs, live custody projection, edit rollback,
/// and Realtime-safe prefill state live here.
class CashTransferDraftState {
  const CashTransferDraftState({
    required this.today,
    required this.editingTransfer,
    required this.fromBucket,
    required this.toBucket,
    required this.spinCount,
    required this.amountController,
    required this.notesController,
    required this.transferredOn,
    required this.parsedAmount,
    required this.baseCustody,
    required this.afterCustody,
    required this.sourceBalance,
    required this.atmSuggestion,
    required this.showChequeOptions,
    required this.recentTransfers,
    required this.isSaving,
    required this.isDirty,
    required this.selectBuckets,
    required this.swapDirection,
    required this.applyQuickAmount,
    required this.markUserTouched,
    required this.setTransferredOn,
    required this.startEditing,
    required this.cancelEdit,
    required this.submit,
    required this.delete,
  });

  final DateTime today;
  final AgentCashTransfer? editingTransfer;
  final RDCustodyBucket fromBucket;
  final RDCustodyBucket toBucket;
  final int spinCount;
  final TextEditingController amountController;
  final TextEditingController notesController;
  final DateTime transferredOn;
  final double parsedAmount;

  /// Live custody state before this drafted transfer (with the edited transfer's original
  /// effect backed out when editing so the preview reflects the net change cleanly).
  final RDCustodySummary baseCustody;

  /// Projected custody state after applying the drafted transfer.
  final RDCustodySummary afterCustody;

  final double sourceBalance;
  final double? atmSuggestion;
  final bool showChequeOptions;
  final List<AgentCashTransfer> recentTransfers;
  final bool isSaving;
  final bool isDirty;

  final void Function(RDCustodyBucket from, RDCustodyBucket to) selectBuckets;
  final VoidCallback swapDirection;
  final void Function(double amount) applyQuickAmount;
  final VoidCallback markUserTouched;
  final void Function(DateTime date) setTransferredOn;
  final void Function(AgentCashTransfer transfer) startEditing;
  final VoidCallback cancelEdit;
  final Future<Result<AgentCashTransfer, String>> Function() submit;
  final Future<Result<void, String>> Function(AgentCashTransfer transfer)
  delete;

  bool get isEditing => editingTransfer != null;
  bool get hasAmount => Money.toPaise(parsedAmount) > 0;
  bool get canSubmit => !isSaving && hasAmount && fromBucket != toBucket;
  double get fromBefore => baseCustody.amountFor(fromBucket);
  double get toBefore => baseCustody.amountFor(toBucket);
  double get fromAfter => afterCustody.amountFor(fromBucket);
  double get toAfter => afterCustody.amountFor(toBucket);
}

/// Owns the transfer sheet's form state, memoized idempotent draft UUID, direction swap,
/// live custody preview math, and submit/delete orchestration.
CashTransferDraftState useCashTransferDraft(
  WidgetRef ref, {
  AgentCashTransfer? initialEditing,
  int recentLimit = 10,
}) {
  final custody = ref.watch(rdCustodySummaryProvider);
  final transfersAsync = ref.watch(agentCashTransfersProvider);
  final isSaving = ref.watch(agentCashTransferControllerProvider).isLoading;
  final today = ref.watch(clockProvider)().toDateOnly();

  final editingTransfer = useState<AgentCashTransfer?>(initialEditing);

  // One UUID per new-transfer draft so retrying after a lost response upserts the same
  // row instead of inserting a duplicate transfer.
  final draftId = useState<String>(const Uuid().v7());

  final initialPair = useMemoized(() {
    final e = initialEditing;
    if (e != null) return (from: e.fromBucket, to: e.toBucket);
    return Money.toPaise(custody.inBank) > 0
        ? (from: RDCustodyBucket.bank, to: RDCustodyBucket.cash)
        : (from: RDCustodyBucket.cash, to: RDCustodyBucket.bank);
  });

  final fromBucket = useState<RDCustodyBucket>(initialPair.from);
  final toBucket = useState<RDCustodyBucket>(initialPair.to);
  final spinCount = useState<int>(0);

  final initialAmountText = useMemoized(() {
    if (initialEditing != null) return _plainAmount(initialEditing.amount);
    if (initialPair.from == RDCustodyBucket.bank &&
        Money.toPaise(custody.inBank) > 0) {
      return _plainAmount(custody.inBank);
    }
    return '';
  });

  final amountController = useTextEditingController(text: initialAmountText);
  final prefilledAmountText = useRef<String>(initialAmountText);
  final notesController = useTextEditingController(
    text: initialEditing?.notes ?? '',
  );
  final transferredOn = useState<DateTime>(
    initialEditing?.transferredOn.toDateOnly() ?? today,
  );
  final userTouched = useRef<bool>(
    initialEditing != null || Money.toPaise(custody.inBank) > 0,
  );

  useEffect(() {
    if (!userTouched.value &&
        editingTransfer.value == null &&
        Money.toPaise(custody.inBank) > 0) {
      userTouched.value = true;
      fromBucket.value = RDCustodyBucket.bank;
      toBucket.value = RDCustodyBucket.cash;
      final filled = _plainAmount(custody.inBank);
      prefilledAmountText.value = filled;
      amountController.text = filled;
    }
    return null;
  }, [custody.inBank]);

  useListenable(amountController);
  useListenable(notesController);

  final parsedAmount = double.tryParse(amountController.text.trim()) ?? 0.0;

  final baseCustody = editingTransfer.value == null
      ? custody
      : custody.previewTransfer(
          fromBucket: editingTransfer.value!.toBucket,
          toBucket: editingTransfer.value!.fromBucket,
          amount: editingTransfer.value!.amount,
        );
  final afterCustody = baseCustody.previewTransfer(
    fromBucket: fromBucket.value,
    toBucket: toBucket.value,
    amount: parsedAmount,
  );

  final sourceBalance = baseCustody.amountFor(fromBucket.value);
  final atmSuggestion =
      fromBucket.value == RDCustodyBucket.bank &&
          toBucket.value == RDCustodyBucket.cash
      ? RDCustodySummary.roundDownAtmSuggestion(sourceBalance)
      : null;

  final showChequeOptions =
      Money.toPaise(custody.cheques) != 0 ||
      fromBucket.value == RDCustodyBucket.cheque ||
      toBucket.value == RDCustodyBucket.cheque;

  void markUserTouched() {
    userTouched.value = true;
  }

  void selectBuckets(RDCustodyBucket from, RDCustodyBucket to) {
    if (from == to) return;
    userTouched.value = true;
    fromBucket.value = from;
    toBucket.value = to;
    if (editingTransfer.value == null) {
      final nextSource = baseCustody.amountFor(from);
      if ((from == RDCustodyBucket.bank && to == RDCustodyBucket.cash) ||
          from == RDCustodyBucket.cheque) {
        if (Money.toPaise(nextSource) > 0) {
          amountController.text = _plainAmount(nextSource);
          return;
        }
      }
      if (from == RDCustodyBucket.cash && to == RDCustodyBucket.bank) {
        amountController.clear();
      }
    }
  }

  void swapDirection() {
    spinCount.value += 1;
    selectBuckets(toBucket.value, fromBucket.value);
  }

  void applyQuickAmount(double amount) {
    userTouched.value = true;
    amountController.text = _plainAmount(amount);
  }

  void setTransferredOn(DateTime date) {
    userTouched.value = true;
    transferredOn.value = date.toDateOnly();
  }

  void startEditing(AgentCashTransfer transfer) {
    userTouched.value = true;
    editingTransfer.value = transfer;
    fromBucket.value = transfer.fromBucket;
    toBucket.value = transfer.toBucket;
    amountController.text = _plainAmount(transfer.amount);
    notesController.text = transfer.notes ?? '';
    transferredOn.value = transfer.transferredOn.toDateOnly();
  }

  void cancelEdit() {
    editingTransfer.value = null;
    draftId.value = const Uuid().v7();
    userTouched.value = true;
    final preferBank = Money.toPaise(custody.inBank) > 0;
    fromBucket.value = preferBank ? RDCustodyBucket.bank : RDCustodyBucket.cash;
    toBucket.value = preferBank ? RDCustodyBucket.cash : RDCustodyBucket.bank;
    final filled = preferBank ? _plainAmount(custody.inBank) : '';
    prefilledAmountText.value = filled;
    amountController.text = filled;
    notesController.clear();
    transferredOn.value = today;
  }

  Future<Result<AgentCashTransfer, String>> submit() {
    final controller = ref.read(agentCashTransferControllerProvider.notifier);
    return controller.saveTransfer(
      id: editingTransfer.value?.id ?? draftId.value,
      fromBucket: fromBucket.value,
      toBucket: toBucket.value,
      amount: parsedAmount,
      transferredOn: transferredOn.value,
      notes: notesController.text,
    );
  }

  Future<Result<void, String>> delete(AgentCashTransfer transfer) async {
    final result = await ref
        .read(agentCashTransferControllerProvider.notifier)
        .deleteTransfer(transfer.id);
    if (result is Success && editingTransfer.value?.id == transfer.id) {
      cancelEdit();
    }
    return result;
  }

  final recentTransfers = (transfersAsync.value ?? const <AgentCashTransfer>[])
      .take(recentLimit)
      .toList(growable: false);

  final editing = editingTransfer.value;
  final isDirty = editing != null
      ? (fromBucket.value != editing.fromBucket ||
            toBucket.value != editing.toBucket ||
            !Money.equals(parsedAmount, editing.amount) ||
            transferredOn.value != editing.transferredOn.toDateOnly() ||
            notesController.text.trim() != (editing.notes ?? ''))
      : (notesController.text.trim().isNotEmpty ||
            transferredOn.value != today ||
            amountController.text.trim() != prefilledAmountText.value);

  return CashTransferDraftState(
    today: today,
    editingTransfer: editingTransfer.value,
    fromBucket: fromBucket.value,
    toBucket: toBucket.value,
    spinCount: spinCount.value,
    amountController: amountController,
    notesController: notesController,
    transferredOn: transferredOn.value,
    parsedAmount: parsedAmount,
    baseCustody: baseCustody,
    afterCustody: afterCustody,
    sourceBalance: sourceBalance,
    atmSuggestion: atmSuggestion,
    showChequeOptions: showChequeOptions,
    recentTransfers: recentTransfers,
    isSaving: isSaving,
    isDirty: isDirty,
    selectBuckets: selectBuckets,
    swapDirection: swapDirection,
    applyQuickAmount: applyQuickAmount,
    markUserTouched: markUserTouched,
    setTransferredOn: setTransferredOn,
    startEditing: startEditing,
    cancelEdit: cancelEdit,
    submit: submit,
    delete: delete,
  );
}

String _plainAmount(double amount) {
  final rounded = Money.round(amount);
  return rounded == rounded.truncateToDouble()
      ? rounded.toInt().toString()
      : rounded.toStringAsFixed(2);
}
