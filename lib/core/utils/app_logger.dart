import 'package:flutter/foundation.dart';

/// Centralized logging helper that suppresses release-mode debug output and
/// redacts JWTs, Bearer tokens, and email addresses from diagnostic strings.
abstract class AppLogger {
  static final RegExp _bearerRegex = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _jwtRegex = RegExp(
    r'\beyJ[A-Za-z0-9_-]{6,}\.[A-Za-z0-9_-]{6,}\.[A-Za-z0-9_-]{6,}\b',
  );
  static final RegExp _emailRegex = RegExp(
    r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b',
  );

  static String redact(String message) {
    return message
        .replaceAll(_bearerRegex, 'Bearer [REDACTED]')
        .replaceAll(_jwtRegex, '[JWT_REDACTED]')
        .replaceAll(_emailRegex, '[EMAIL_REDACTED]');
  }

  static void log(String message) {
    if (kReleaseMode) return;
    debugPrint(redact(message));
  }
}
