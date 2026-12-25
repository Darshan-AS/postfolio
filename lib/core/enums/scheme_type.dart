import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/i18n/strings.g.dart';

@JsonEnum()
enum OneTimeSchemeType {
  timeDeposit(shortName: 'TD'),
  monthlyIncomeScheme(shortName: 'MIS'),
  nationalSavingsCertificate(shortName: 'NSC'),
  kisanVikasPatra(shortName: 'KVP');

  final String shortName;

  const OneTimeSchemeType({required this.shortName});

  String get displayName => t.enums.oneTimeSchemeType[name] ?? name;
}

enum TenureInputType { singleFixed, fixedOptions, derived }

@JsonEnum()
enum RecurringSchemeType {
  recurringDeposit(shortName: 'RD');

  final String shortName;

  const RecurringSchemeType({required this.shortName});

  String get displayName => t.enums.recurringSchemeType[name] ?? name;
}

extension RecurringSchemeRules on RecurringSchemeType {
  TenureInputType get tenureInputType => TenureInputType.singleFixed;

  List<int> get allowedTenuresInYears => switch (this) {
    RecurringSchemeType.recurringDeposit => const [5],
  };

  int get defaultTenureYears => allowedTenuresInYears.first;
}

extension OneTimeSchemeRules on OneTimeSchemeType {
  TenureInputType get tenureInputType => switch (this) {
    OneTimeSchemeType.timeDeposit => TenureInputType.fixedOptions,
    OneTimeSchemeType.monthlyIncomeScheme ||
    OneTimeSchemeType.nationalSavingsCertificate => TenureInputType.singleFixed,
    OneTimeSchemeType.kisanVikasPatra => TenureInputType.derived,
  };

  List<int> get allowedTenuresInYears => switch (this) {
    OneTimeSchemeType.timeDeposit => const [1, 2, 3, 5],
    OneTimeSchemeType.monthlyIncomeScheme ||
    OneTimeSchemeType.nationalSavingsCertificate => const [5],
    OneTimeSchemeType.kisanVikasPatra => const [], // Custom inputs used
  };

  int get defaultTenureYears => tenureInputType == TenureInputType.derived
      ? 9
      : allowedTenuresInYears.first;
}
