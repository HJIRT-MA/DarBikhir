import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenBundle {
  const TokenBundle({
    required this.accessToken,
    this.refreshToken,
    this.idToken,
    this.accessTokenExpiration,
  });

  factory TokenBundle.fromJson(Map<String, dynamic> json) {
    final rawExpiration = json['accessTokenExpiration'] as String?;
    return TokenBundle(
      accessToken: json['accessToken'] as String? ?? '',
      refreshToken: json['refreshToken'] as String?,
      idToken: json['idToken'] as String?,
      accessTokenExpiration:
          rawExpiration != null ? DateTime.tryParse(rawExpiration) : null,
    );
  }

  final String accessToken;
  final String? refreshToken;
  final String? idToken;
  final DateTime? accessTokenExpiration;

  bool get isAccessTokenExpired {
    final expiration = accessTokenExpiration;
    if (expiration == null) {
      return false;
    }
    return DateTime.now()
        .toUtc()
        .isAfter(expiration.toUtc().subtract(const Duration(seconds: 30)));
  }

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'idToken': idToken,
        'accessTokenExpiration': accessTokenExpiration?.toUtc().toIso8601String(),
      };
}

abstract interface class TokenStorage {
  Future<TokenBundle?> readTokens();
  Future<void> saveTokens(TokenBundle tokens);
  Future<void> clearTokens();
}

class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _tokensKey = 'darbikhir_auth_tokens';

  final FlutterSecureStorage _storage;

  @override
  Future<TokenBundle?> readTokens() async {
    final raw = await _storage.read(key: _tokensKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final bundle = TokenBundle.fromJson(decoded);
      return bundle.accessToken.isEmpty ? null : bundle;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveTokens(TokenBundle tokens) async {
    await _storage.write(
      key: _tokensKey,
      value: jsonEncode(tokens.toJson()),
    );
  }

  @override
  Future<void> clearTokens() async {
    await _storage.delete(key: _tokensKey);
  }
}
