import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/i18n/strings.g.dart';

@JsonEnum()
enum RDExtensionMode {
  withDeposits,
  withoutDeposits;

  String get displayName => t.enums.rdExtensionMode[name] ?? name;

  String toJson() => switch (this) {
    RDExtensionMode.withDeposits => 'withDeposits',
    RDExtensionMode.withoutDeposits => 'withoutDeposits',
  };
}
