import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

/// Only a user registered with this exact email receives Admin privileges.
const String kAdminEmail = 'rufetmensimli196@gmail.com';

class SecurityHelper {
  SecurityHelper._();

  static final Random _rng = Random.secure();

  static String generateSalt([int length = 16]) {
    final bytes = List<int>.generate(length, (_) => _rng.nextInt(256));
    return base64Url.encode(bytes);
  }

  /// Salted iterated SHA-256 hash stored as `salt$rounds$digest`.
  /// Never stores passwords in plain text.
  static String hashPassword(String plainPassword, {String? salt, int rounds = 12000}) {
    final useSalt = salt ?? generateSalt();
    List<int> bytes = utf8.encode('$useSalt:$plainPassword');
    for (var i = 0; i < rounds; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return '$useSalt\$$rounds\$${base64Url.encode(bytes)}';
  }

  static bool verifyPassword(String plainPassword, String storedHash) {
    final parts = storedHash.split('\$');
    if (parts.length != 3) return false;
    final salt = parts[0];
    final rounds = int.tryParse(parts[1]);
    final expected = parts[2];
    if (rounds == null) return false;
    final candidate = hashPassword(plainPassword, salt: salt, rounds: rounds);
    final actual = candidate.split('\$')[2];
    return _constantTimeEquals(actual, expected);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static String generate6DigitCode() {
    final code = 100000 + _rng.nextInt(900000);
    return code.toString();
  }

  static bool isAdminEmail(String email) {
    return email.trim().toLowerCase() == kAdminEmail.toLowerCase();
  }
}
