import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:postfolio/core/enums/start_tab.dart';
import 'package:postfolio/core/providers/theme_provider.dart';
import 'package:postfolio/core/enums/sort_direction.dart';
import 'package:postfolio/core/enums/one_time_deposit_status.dart';
import 'package:postfolio/core/enums/recurring_deposit_status.dart';
import 'package:postfolio/core/enums/maturity_urgency.dart';
import 'package:postfolio/core/enums/scheme_type.dart';
import 'package:postfolio/features/customers/domain/customer_search_criteria.dart';
import 'package:postfolio/features/one_time_deposits/domain/otd_search_criteria.dart';
import 'package:postfolio/features/recurring_deposits/domain/rd_search_criteria.dart';

part 'storage_service.g.dart';

@Riverpod(keepAlive: true)
SharedPreferences sharedPreferences(Ref ref) {
  throw UnimplementedError('Initialize sharedPreferences in main.dart');
}

@Riverpod(keepAlive: true)
StorageService storageService(Ref ref) {
  return StorageService(ref.watch(sharedPreferencesProvider));
}

class StorageService {
  final SharedPreferences _prefs;

  StorageService(this._prefs);

  // Device-level settings preserved across logout (theme, haptics, masking, start tab).
  static const _demoModeKey = 'demo_mode_enabled';
  static const _themeModeKey = 'theme_mode';
  static const _useDynamicColorKey = 'use_dynamic_color';
  static const _startTabKey = 'default_start_tab';
  static const _hapticsEnabledKey = 'haptics_enabled';
  static const _maskSensitiveIdsKey = 'mask_sensitive_ids';
  static const _lastSeenVersionKey = 'last_seen_app_version';
  static const _lastUpdatePromptedAtKey = 'last_update_prompted_at_ms';

  // User-session data cleared on logout (per-agent list sort/filter state & contacts sync).
  static const _contactsSyncEnabledKey = 'contacts_sync_enabled';
  static const _contactsSyncedCountKey = 'contacts_synced_count';
  static const _contactsLastSyncedAtKey = 'contacts_last_synced_at_ms';
  static const _customerSortFieldKey = 'customer_sort_field';
  static const _customerSortDirectionKey = 'customer_sort_direction';

  static const _otdSortFieldKey = 'otd_sort_field';
  static const _otdSortDirectionKey = 'otd_sort_direction';
  static const _otdStatusFiltersKey = 'otd_status_filters';
  static const _otdUrgencyFiltersKey = 'otd_urgency_filters';
  static const _otdSchemeFiltersKey = 'otd_scheme_filters';

  static const _rdSortFieldKey = 'rd_sort_field';
  static const _rdSortDirectionKey = 'rd_sort_direction';
  static const _rdStatusFiltersKey = 'rd_status_filters_v2';
  static const _legacyRdStatusFiltersKey = 'rd_status_filters';
  static const _rdUrgencyFiltersKey = 'rd_urgency_filters';

  bool get isDemoMode => _prefs.getBool(_demoModeKey) ?? false;

  Future<void> setDemoMode(bool value) => _prefs.setBool(_demoModeKey, value);

  // App Preferences
  bool getUseDynamicColor() => _prefs.getBool(_useDynamicColorKey) ?? true;

  Future<void> setUseDynamicColor(bool value) =>
      _prefs.setBool(_useDynamicColorKey, value);

  AppStartTab getStartTab() {
    final tabString = _prefs.getString(_startTabKey);
    if (tabString != null) {
      return AppStartTab.values.firstWhere(
        (e) => e.name == tabString,
        orElse: () => AppStartTab.dashboard,
      );
    }
    return AppStartTab.dashboard;
  }

  Future<void> setStartTab(AppStartTab tab) =>
      _prefs.setString(_startTabKey, tab.name);

  bool getHapticsEnabled() => _prefs.getBool(_hapticsEnabledKey) ?? true;

  Future<void> setHapticsEnabled(bool value) =>
      _prefs.setBool(_hapticsEnabledKey, value);

  bool getMaskSensitiveIds() => _prefs.getBool(_maskSensitiveIdsKey) ?? false;

  Future<void> setMaskSensitiveIds(bool value) =>
      _prefs.setBool(_maskSensitiveIdsKey, value);

  String? getLastSeenVersion() => _prefs.getString(_lastSeenVersionKey);

  Future<void> setLastSeenVersion(String version) =>
      _prefs.setString(_lastSeenVersionKey, version);

  DateTime? getLastUpdatePromptedAt() {
    final ms = _prefs.getInt(_lastUpdatePromptedAtKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> setLastUpdatePromptedAt(DateTime timestamp) =>
      _prefs.setInt(_lastUpdatePromptedAtKey, timestamp.millisecondsSinceEpoch);

  bool getContactsSyncEnabled() =>
      _prefs.getBool(_contactsSyncEnabledKey) ?? false;

  Future<void> setContactsSyncEnabled(bool value) =>
      _prefs.setBool(_contactsSyncEnabledKey, value);

  int getContactsSyncedCount() => _prefs.getInt(_contactsSyncedCountKey) ?? 0;

  Future<void> setContactsSyncedCount(int count) =>
      _prefs.setInt(_contactsSyncedCountKey, count);

  DateTime? getContactsLastSyncedAt() {
    final ms = _prefs.getInt(_contactsLastSyncedAtKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> setContactsLastSyncedAt(DateTime timestamp) =>
      _prefs.setInt(_contactsLastSyncedAtKey, timestamp.millisecondsSinceEpoch);

  Future<void> clearContactsSyncState() async {
    await Future.wait([
      _prefs.remove(_contactsSyncEnabledKey),
      _prefs.remove(_contactsSyncedCountKey),
      _prefs.remove(_contactsLastSyncedAtKey),
    ]);
  }

  /// Removes only user-session keys on logout while preserving device-level
  /// settings (theme, dynamic color, haptics, PII masking, default start tab).
  Future<void> clearUserData() async {
    await Future.wait([clearListCriteria(), clearContactsSyncState()]);
  }

  Future<void> clearListCriteria() async {
    await Future.wait([
      _prefs.remove(_customerSortFieldKey),
      _prefs.remove(_customerSortDirectionKey),
      _prefs.remove(_otdSortFieldKey),
      _prefs.remove(_otdSortDirectionKey),
      _prefs.remove(_otdStatusFiltersKey),
      _prefs.remove(_otdUrgencyFiltersKey),
      _prefs.remove(_otdSchemeFiltersKey),
      _prefs.remove(_rdSortFieldKey),
      _prefs.remove(_rdSortDirectionKey),
      _prefs.remove(_rdStatusFiltersKey),
      _prefs.remove(_legacyRdStatusFiltersKey),
      _prefs.remove(_rdUrgencyFiltersKey),
    ]);
  }

  // Theme
  AppThemeMode getThemeMode() {
    final modeString = _prefs.getString(_themeModeKey);
    if (modeString != null) {
      return AppThemeMode.values.firstWhere(
        (e) => e.name == modeString,
        orElse: () => AppThemeMode.system,
      );
    }
    return AppThemeMode.system;
  }

  Future<void> setThemeMode(AppThemeMode mode) =>
      _prefs.setString(_themeModeKey, mode.name);

  // Customers Criteria
  CustomerSortField? getCustomerSortField() {
    final fieldString = _prefs.getString(_customerSortFieldKey);
    if (fieldString == null) return null;
    return CustomerSortField.values
        .where((e) => e.name == fieldString)
        .firstOrNull;
  }

  Future<void> setCustomerSortField(CustomerSortField field) =>
      _prefs.setString(_customerSortFieldKey, field.name);

  SortDirection? getCustomerSortDirection() {
    final dirString = _prefs.getString(_customerSortDirectionKey);
    if (dirString == null) return null;
    return SortDirection.values.where((e) => e.name == dirString).firstOrNull;
  }

  Future<void> setCustomerSortDirection(SortDirection direction) =>
      _prefs.setString(_customerSortDirectionKey, direction.name);

  // One-Time Deposits Criteria
  OTDSortField? getOTDSortField() {
    final fieldString = _prefs.getString(_otdSortFieldKey);
    if (fieldString == null) return null;
    return OTDSortField.values.where((e) => e.name == fieldString).firstOrNull;
  }

  Future<void> setOTDSortField(OTDSortField field) =>
      _prefs.setString(_otdSortFieldKey, field.name);

  SortDirection? getOTDSortDirection() {
    final dirString = _prefs.getString(_otdSortDirectionKey);
    if (dirString == null) return null;
    return SortDirection.values.where((e) => e.name == dirString).firstOrNull;
  }

  Future<void> setOTDSortDirection(SortDirection direction) =>
      _prefs.setString(_otdSortDirectionKey, direction.name);

  List<OneTimeDepositStatus>? getOTDStatusFilters() {
    final strings = _prefs.getStringList(_otdStatusFiltersKey);
    if (strings == null) return null;
    return strings
        .map(
          (s) =>
              OneTimeDepositStatus.values.where((e) => e.name == s).firstOrNull,
        )
        .nonNulls
        .toList();
  }

  Future<void> setOTDStatusFilters(List<OneTimeDepositStatus> filters) => _prefs
      .setStringList(_otdStatusFiltersKey, filters.map((e) => e.name).toList());

  List<MaturityUrgency>? getOTDUrgencyFilters() {
    final strings = _prefs.getStringList(_otdUrgencyFiltersKey);
    if (strings == null) return null;
    return strings
        .map(
          (s) => MaturityUrgency.values.where((e) => e.name == s).firstOrNull,
        )
        .nonNulls
        .toList();
  }

  Future<void> setOTDUrgencyFilters(List<MaturityUrgency> filters) =>
      _prefs.setStringList(
        _otdUrgencyFiltersKey,
        filters.map((e) => e.name).toList(),
      );

  List<OneTimeSchemeType>? getOTDSchemeFilters() {
    final strings = _prefs.getStringList(_otdSchemeFiltersKey);
    if (strings == null) return null;
    return strings
        .map(
          (s) => OneTimeSchemeType.values.where((e) => e.name == s).firstOrNull,
        )
        .nonNulls
        .toList();
  }

  Future<void> setOTDSchemeFilters(List<OneTimeSchemeType> filters) => _prefs
      .setStringList(_otdSchemeFiltersKey, filters.map((e) => e.name).toList());

  // Recurring Deposits Criteria
  RDSortField? getRDSortField() {
    final fieldString = _prefs.getString(_rdSortFieldKey);
    if (fieldString == null) return null;
    return RDSortField.values.where((e) => e.name == fieldString).firstOrNull;
  }

  Future<void> setRDSortField(RDSortField field) =>
      _prefs.setString(_rdSortFieldKey, field.name);

  SortDirection? getRDSortDirection() {
    final dirString = _prefs.getString(_rdSortDirectionKey);
    if (dirString == null) return null;
    return SortDirection.values.where((e) => e.name == dirString).firstOrNull;
  }

  Future<void> setRDSortDirection(SortDirection direction) =>
      _prefs.setString(_rdSortDirectionKey, direction.name);

  List<RecurringDepositStatus>? getRDStatusFilters() {
    final strings = _prefs.getStringList(_rdStatusFiltersKey);
    if (strings == null) return null;
    return strings
        .map(
          (s) => RecurringDepositStatus.values
              .where((e) => e.name == s)
              .firstOrNull,
        )
        .nonNulls
        .toList();
  }

  Future<void> setRDStatusFilters(List<RecurringDepositStatus> filters) =>
      _prefs.setStringList(
        _rdStatusFiltersKey,
        filters.map((e) => e.name).toList(),
      );

  List<MaturityUrgency>? getRDUrgencyFilters() {
    final strings = _prefs.getStringList(_rdUrgencyFiltersKey);
    if (strings == null) return null;
    return strings
        .map(
          (s) => MaturityUrgency.values.where((e) => e.name == s).firstOrNull,
        )
        .nonNulls
        .toList();
  }

  Future<void> setRDUrgencyFilters(List<MaturityUrgency> filters) => _prefs
      .setStringList(_rdUrgencyFiltersKey, filters.map((e) => e.name).toList());
}
