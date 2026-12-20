import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

class PkcePair {
  const PkcePair({
    required this.codeVerifier,
    required this.codeChallenge,
  });

  final String codeVerifier;
  final String codeChallenge;
}

class PkceUtils {
  PkceUtils._();

  static final Random _random = Random.secure();

  static PkcePair generatePair() {
    final verifier = _randomBase64Url(64);
    final challenge = generateCodeChallenge(verifier);
    return PkcePair(
      codeVerifier: verifier,
      codeChallenge: challenge,
    );
  }

  static String generateCodeChallenge(String codeVerifier) {
    final bytes = ascii.encode(codeVerifier);
    final digest = sha256.convert(bytes);
    return _base64UrlNoPadding(digest.bytes);
  }

  static String generateState() => _randomBase64Url(32);

  static String _randomBase64Url(int byteLength) {
    final bytes = List<int>.generate(byteLength, (_) => _random.nextInt(256));
    return _base64UrlNoPadding(bytes);
  }

  static String _base64UrlNoPadding(List<int> bytes) {
    return base64UrlEncode(bytes).replaceAll('=', '');
  }
}
