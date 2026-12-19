import 'package:freezed_annotation/freezed_annotation.dart';

part 'contact_sync_models.freezed.dart';

/// Result of requesting Android runtime Contacts permissions.
enum ContactsPermissionResult { granted, denied, permanentlyDenied }

/// A single privacy-safe customer contact payload synced into Postfolio's
/// isolated Android `ContactsContract` account.
///
/// Sensitive KYC/financial identifiers (Aadhaar, PAN, CIF, account numbers,
/// rupee balances) are intentionally excluded because any third-party app with
/// `READ_CONTACTS` can inspect `ContactsContract` rows.
@freezed
sealed class SyncedContactEntry with _$SyncedContactEntry {
  const SyncedContactEntry._();

  const factory SyncedContactEntry({
    required String customerId,
    required String displayName,
    required String phoneE164,
    String? email,
    String? address,
    String? birthdayIso,
    required String profileActionTitle,
    required String profileActionSubtitle,
    required String contentHash,
  }) = _SyncedContactEntry;

  Map<String, Object?> toChannelMap() => <String, Object?>{
    'customerId': customerId,
    'displayName': displayName,
    'phoneE164': phoneE164,
    'email': email,
    'address': address,
    'birthdayIso': birthdayIso,
    'profileActionTitle': profileActionTitle,
    'profileActionSubtitle': profileActionSubtitle,
    'contentHash': contentHash,
  };
}

/// Deep-link action triggered when the agent taps one of Postfolio's custom
/// `<ContactsDataKind>` rows inside the Android Contacts app.
@freezed
sealed class ContactAction with _$ContactAction {
  const factory ContactAction.viewProfile(String customerId) =
      ContactActionViewProfile;
}

/// Result counts returned by the native Android incremental sync.
@freezed
sealed class ContactSyncStats with _$ContactSyncStats {
  const factory ContactSyncStats({
    @Default(0) int synced,
    @Default(0) int inserted,
    @Default(0) int updated,
    @Default(0) int deleted,
    @Default(0) int unchanged,
  }) = _ContactSyncStats;
}

/// UI-facing state of Device Contacts Sync.
@freezed
sealed class ContactSyncState with _$ContactSyncState {
  const factory ContactSyncState({
    required bool isSupported,
    @Default(false) bool enabled,
    @Default(false) bool isSyncing,
    @Default(0) int syncedCount,
    DateTime? lastSyncedAt,
    @Default(false) bool permissionPermanentlyDenied,
    String? lastError,
  }) = _ContactSyncState;
}
