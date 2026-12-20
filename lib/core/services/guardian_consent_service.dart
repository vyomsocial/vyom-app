import 'package:supabase_flutter/supabase_flutter.dart';

class GuardianConsentSnapshot {
  const GuardianConsentSnapshot({
    required this.status,
    required this.canRequest,
    required this.hasRequest,
    required this.cooldownSecondsRemaining,
    this.guardianEmail,
    this.verifiedAt,
  });

  final String status;
  final bool canRequest;
  final bool hasRequest;
  final int cooldownSecondsRemaining;
  final String? guardianEmail;
  final DateTime? verifiedAt;

  factory GuardianConsentSnapshot.fromResponse(Object? response) {
    if (response is! Map || response['ok'] != true) {
      throw StateError('Guardian consent status is unavailable.');
    }

    final status = response['status']?.toString();
    if (status == null ||
        !const {
          'pending_verification',
          'verified',
          'declined',
          'revoked',
          'not_required',
        }.contains(status)) {
      throw StateError('Guardian consent status is invalid.');
    }

    return GuardianConsentSnapshot(
      status: status,
      canRequest: response['can_request'] == true,
      hasRequest: response['has_request'] == true,
      cooldownSecondsRemaining:
          (response['cooldown_seconds_remaining'] as num?)?.toInt() ?? 0,
      guardianEmail: response['guardian_email']?.toString(),
      verifiedAt: DateTime.tryParse(response['verified_at']?.toString() ?? ''),
    );
  }
}

class GuardianConsentService {
  GuardianConsentService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<GuardianConsentSnapshot> loadStatus() async {
    try {
      final response = await _client.rpc(
        'vyom_guardian_consent_request_status_v1',
      );
      return GuardianConsentSnapshot.fromResponse(response);
    } on PostgrestException {
      throw StateError('Guardian consent status could not be refreshed.');
    }
  }

  Future<bool> updateGuardianEmail(String email) async {
    final response = await _client.rpc(
      'vyom_guardian_consent_update_email_v1',
      params: {'p_guardian_email': email.trim()},
    );
    final result = _responseMap(response);
    if (result?['ok'] != true) {
      switch (result?['reason']) {
        case 'invalid_email':
          throw StateError('Enter a valid guardian email address.');
        case 'not_eligible':
          throw StateError(
            'Guardian consent is not available for this account.',
          );
        default:
          throw StateError('Guardian email could not be updated.');
      }
    }
    return result?['unchanged'] != true;
  }

  Future<void> requestConsent() async {
    final response = await _invoke('request');
    if (response['success'] != true ||
        response['status'] != 'pending' ||
        response['email_request'] != 'accepted' ||
        response['delivery_confirmed'] != false) {
      throw StateError('Guardian email request was not confirmed.');
    }
  }

  Future<void> revokeConsent() async {
    final response = await _invoke('revoke');
    if (response['success'] != true || response['status'] != 'revoked') {
      throw StateError('Guardian consent could not be revoked.');
    }
  }

  Future<Map<String, dynamic>> _invoke(String action) async {
    try {
      final response = await _client.functions.invoke(
        'guardian-consent',
        body: {'action': action},
      );
      final result = _responseMap(response.data);
      if (response.status < 200 || response.status >= 300 || result == null) {
        throw StateError(_errorMessage(result));
      }
      return result;
    } on FunctionException catch (error) {
      throw StateError(_errorMessage(_responseMap(error.details)));
    }
  }

  static Map<String, dynamic>? _responseMap(Object? value) {
    if (value is! Map) return null;
    return value.map((key, item) => MapEntry(key.toString(), item));
  }

  static String _errorMessage(Map<String, dynamic>? response) {
    final missing = response?['missing_configuration'];
    if (missing is List && missing.isNotEmpty) {
      final names = missing.map((name) => name.toString()).join(', ');
      return 'Guardian consent email is not configured. Missing: $names.';
    }
    final message = response?['error']?.toString();
    if (message != null && message.isNotEmpty) return message;
    return 'Guardian consent request could not be completed.';
  }
}
