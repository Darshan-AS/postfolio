/// Pure core summary of unsettled agent float (receivable or cash in hand)
/// evaluated before closing or discontinuing a deposit.
typedef DepositClosureFinancialWarning = ({
  double receivableAmount,
  double inHandAmount,
  bool hasWarnings,
});
