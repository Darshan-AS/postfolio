import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:postfolio/features/contacts_sync/domain/contact_sync_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'contacts_sync_bridge.g.dart';

/// Platform abstraction over Postfolio's Android `ContactsContract` account
/// sync and custom Contacts-card deep-link intents.
abstract interface class ContactsSyncBridge {
  /// Whether this runtime supports isolated Android Contacts sync.
  bool get isSupported;

  /// Whether Android Contacts read/write permissions are currently granted.
  Future<bool> hasPermission();

  /// Requests Android Contacts permissions at runtime.
  Future<ContactsPermissionResult> requestPermission();

  /// Opens the system App Settings page so the user can grant Contacts access.
  Future<bool> openAppSettings();

  /// Incrementally syncs [entries] under Postfolio's isolated Android account.
  Future<ContactSyncStats> syncContacts({
    required String accountName,
    required List<SyncedContactEntry> entries,
  });

  /// Purges all Postfolio-owned raw contacts and removes the Android account.
  Future<int> clearContacts();

  /// Consumes a cold-start Contact-card action intent if the app was launched
  /// from Android Contacts.
  Future<ContactAction?> getInitialContactAction();

  /// Broadcast stream of warm-start Contact-card actions while the app is open.
  Stream<ContactAction> get onContactAction;
}

@Riverpod(keepAlive: true)
ContactsSyncBridge contactsSyncBridge(Ref ref) {
  final bridge = MethodChannelContactsSyncBridge();
  ref.onDispose(bridge.dispose);
  return bridge;
}

class MethodChannelContactsSyncBridge implements ContactsSyncBridge {
  MethodChannelContactsSyncBridge({
    MethodChannel? channel,
    bool? isSupportedOverride,
  }) : _channel = channel ?? const MethodChannel(_channelName),
       _isSupportedOverride = isSupportedOverride {
    if (isSupported) {
      _channel.setMethodCallHandler(_handleNativeCall);
    }
  }

  static const String _channelName = 'dev.darshanas.postfolio/contacts_sync';

  /// Soft-launch gate: kept disabled and hidden from agents until the
  /// Household / Account Maintainer feature ships to resolve shared family
  /// phone numbers cleanly.
  static const bool featureEnabled = false;

  final MethodChannel _channel;
  final bool? _isSupportedOverride;
  final StreamController<ContactAction> _actionController =
      StreamController<ContactAction>.broadcast();

  @override
  bool get isSupported =>
      _isSupportedOverride ??
      (featureEnabled &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android);

  @override
  Stream<ContactAction> get onContactAction => _actionController.stream;

  Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onContactAction') {
      final action = _parseAction(call.arguments);
      if (action != null && !_actionController.isClosed) {
        _actionController.add(action);
      }
    }
  }

  @override
  Future<bool> hasPermission() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ContactsPermissionResult> requestPermission() async {
    if (!isSupported) return ContactsPermissionResult.denied;
    try {
      final raw = await _channel.invokeMethod<String>('requestPermission');
      return switch (raw) {
        'granted' => ContactsPermissionResult.granted,
        'permanentlyDenied' => ContactsPermissionResult.permanentlyDenied,
        _ => ContactsPermissionResult.denied,
      };
    } catch (_) {
      return ContactsPermissionResult.denied;
    }
  }

  @override
  Future<bool> openAppSettings() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('openAppSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ContactSyncStats> syncContacts({
    required String accountName,
    required List<SyncedContactEntry> entries,
  }) async {
    if (!isSupported) return const ContactSyncStats();
    final raw = await _channel
        .invokeMapMethod<String, dynamic>('syncContacts', <String, Object?>{
          'accountName': accountName,
          'contacts': entries.map((e) => e.toChannelMap()).toList(),
        });
    return ContactSyncStats(
      synced: (raw?['synced'] as num?)?.toInt() ?? entries.length,
      inserted: (raw?['inserted'] as num?)?.toInt() ?? 0,
      updated: (raw?['updated'] as num?)?.toInt() ?? 0,
      deleted: (raw?['deleted'] as num?)?.toInt() ?? 0,
      unchanged: (raw?['unchanged'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<int> clearContacts() async {
    if (!isSupported) return 0;
    return await _channel.invokeMethod<int>('clearContacts') ?? 0;
  }

  @override
  Future<ContactAction?> getInitialContactAction() async {
    if (!isSupported) return null;
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getInitialContactAction',
      );
      return _parseAction(raw);
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    if (isSupported) {
      _channel.setMethodCallHandler(null);
    }
    _actionController.close();
  }

  static ContactAction? _parseAction(Object? raw) {
    if (raw is! Map) return null;
    final type = raw['type']?.toString().trim();
    final customerId = raw['customerId']?.toString().trim();
    if (customerId == null || customerId.isEmpty) return null;
    return switch (type) {
      'view_profile' => ContactAction.viewProfile(customerId),
      _ => null,
    };
  }
}
