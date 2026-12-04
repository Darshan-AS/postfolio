import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:postfolio/i18n/strings.g.dart';

@JsonEnum()
enum ClosureReason {
  matured,
  premature,
  handedOff;

  String get displayName => t.enums.closureReason[name] ?? name;

  String toJson() => switch (this) {
    ClosureReason.matured => 'matured',
    ClosureReason.premature => 'premature',
    ClosureReason.handedOff => 'handedOff',
  };
}
