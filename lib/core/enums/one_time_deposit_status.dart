import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/i18n/strings.g.dart';

@JsonEnum()
enum OneTimeDepositStatus {
  active,
  closed;

  String get displayName => t.enums.oneTimeDepositStatus[name] ?? name;

  String toJson() => switch (this) {
    OneTimeDepositStatus.active => 'active',
    OneTimeDepositStatus.closed => 'closed',
  };
}
