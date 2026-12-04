import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/i18n/strings.g.dart';

@JsonEnum()
enum RecurringDepositStatus {
  active,
  discontinued,
  closed;

  String get displayName => t.enums.recurringDepositStatus[name] ?? name;

  String toJson() => switch (this) {
    RecurringDepositStatus.active => 'active',
    RecurringDepositStatus.discontinued => 'discontinued',
    RecurringDepositStatus.closed => 'closed',
  };
}
