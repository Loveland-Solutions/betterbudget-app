// Recovery key and data key management per ADR 0001: one 256-bit data key
// encrypts the database, every backup, and the phone snapshot/inbox files.
// It is derived (HKDF-SHA256) from a recovery key the user keeps, so the
// same key opens the ledger and its backups on any device, with no key
// leaving this device except through the recovery key itself.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

export 'recovery_key.dart';

/// Thrown when there is no platform secure store to hold the data key
/// (Linux without a Secret Service running). The caller should ask for the
/// recovery key at launch instead and keep the data key in memory only.
class NoSecureStoreException implements Exception {}

/// Wraps `flutter_secure_storage` with the per-platform options ADR 0001
/// calls for: Keychain "this device only" on macOS and iOS, Android
/// Keystore, Windows DPAPI, the Secret Service on Linux. Nothing here is
/// synced between devices.
class KeyStore {
  KeyStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.unlocked_this_device,
              synchronizable: false,
            ),
            mOptions: MacOsOptions(
              accessibility: KeychainAccessibility.unlocked_this_device,
              synchronizable: false,
            ),
            aOptions: AndroidOptions(),
          );

  final FlutterSecureStorage _storage;
  static const _dataKeyKey = 'betterbudget.dataKey';

  /// Where an earlier build kept the recovery key's text so Settings could
  /// show it again. The recovery key is now shown once and never stored
  /// (owner, 2026-09-28), so this is only ever deleted.
  static const _legacyRecoveryKeyKey = 'betterbudget.recoveryKeyDisplay';

  /// The stored data key, or null if none has been set yet. Throws
  /// [NoSecureStoreException] on Linux with no Secret Service.
  Future<Uint8List?> readDataKey() async {
    final value = await _read(_dataKeyKey);
    return value == null ? null : base64Decode(value);
  }

  Future<void> writeDataKey(Uint8List key) =>
      _write(_dataKeyKey, base64Encode(key));

  /// Whether the recovery key was saved, copied, typed or checked here. Kept
  /// beside the data key, not in the ledger, so starting a new ledger or
  /// restoring a backup doesn't change it.
  static const _keySavedKey = 'betterbudget.recoveryKeySaved';

  Future<bool?> readKeySaved() async {
    final v = await _read(_keySavedKey);
    return v == null ? null : v == '1';
  }

  Future<void> writeKeySaved(bool saved) =>
      _write(_keySavedKey, saved ? '1' : '0');

  /// Deletes a recovery key an earlier build stored. Never throws: a store
  /// that can't be reached has nothing in it to delete.
  Future<void> forgetStoredRecoveryKey() async {
    try {
      await _storage.delete(key: _legacyRecoveryKeyKey);
    } on Object catch (e) {
      debugPrint('Couldn’t clear an old recovery key: $e');
    }
  }

  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } on Object catch (e) {
      if (_isMissingSecretService(e)) throw NoSecureStoreException();
      rethrow;
    }
  }

  Future<void> _write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on Object catch (e) {
      if (_isMissingSecretService(e)) throw NoSecureStoreException();
      rethrow;
    }
  }

  /// `flutter_secure_storage`'s Linux backend throws when libsecret has no
  /// Secret Service to talk to (no GNOME Keyring or KWallet running).
  static bool _isMissingSecretService(Object e) =>
      defaultTargetPlatform == TargetPlatform.linux &&
      e.toString().toLowerCase().contains('secret');
}
