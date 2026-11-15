import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/auth_api.dart';
import '../domain/auth_models.dart';

class SecureSessionStore implements SessionStore {
  SecureSessionStore({required String scope, FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage(),
      _key = 'nw_pad.auth.session.v1.${base64Url.encode(utf8.encode(scope))}';

  final FlutterSecureStorage _storage;
  final String _key;

  @override
  Future<StoredSession?> read() async {
    final value = await _storage.read(key: _key);
    if (value == null) return null;
    try {
      final decoded = jsonDecode(value);
      if (decoded is! Map<String, dynamic>) throw const FormatException();
      if (decoded['signedOut'] == true) return null;
      return StoredSession.fromJson(Map<String, Object?>.from(decoded));
    } on FormatException {
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(StoredSession session) =>
      _storage.write(key: _key, value: jsonEncode(session.toJson()));

  @override
  Future<void> clear() async {
    // If deletion fails after writing, the tombstone still prevents restoration.
    try {
      await _storage.write(key: _key, value: '{"signedOut":true}');
    } on Exception {
      await _storage.delete(key: _key);
      return;
    }
    try {
      await _storage.delete(key: _key);
    } on Exception {
      // Retain the signed-out tombstone.
    }
  }
}
