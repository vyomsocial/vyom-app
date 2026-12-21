import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/storage_media_service.dart';

class IdentityVerificationStatusSnapshot {
  const IdentityVerificationStatusSnapshot({
    required this.status,
    required this.isVerified,
    required this.canApplyForVerifiedBadge,
    required this.entitlementTier,
    this.applicationId,
    this.fullLegalName,
    this.documentType,
    this.documentCountry,
    this.rejectionReason,
    this.requestedInfoMessage,
    this.submittedAt,
    this.reviewedAt,
  });

  factory IdentityVerificationStatusSnapshot.fromJson(
    Map<String, dynamic> json,
  ) {
    final app = json['application'] is Map
        ? Map<String, dynamic>.from(json['application'] as Map)
        : null;
    return IdentityVerificationStatusSnapshot(
      status: (app?['status'] ?? json['status'] ?? 'not_applied').toString(),
      isVerified: json['is_verified'] == true,
      canApplyForVerifiedBadge: json['can_apply_for_verified_badge'] == true,
      entitlementTier: (json['entitlement_tier'] ?? 'free').toString(),
      applicationId: app?['id']?.toString(),
      fullLegalName: app?['full_legal_name']?.toString(),
      documentType: app?['document_type']?.toString(),
      documentCountry: app?['document_country']?.toString(),
      rejectionReason: app?['rejection_reason']?.toString(),
      requestedInfoMessage: app?['requested_info_message']?.toString(),
      submittedAt: DateTime.tryParse(app?['submitted_at']?.toString() ?? ''),
      reviewedAt: DateTime.tryParse(app?['reviewed_at']?.toString() ?? ''),
    );
  }

  final String status;
  final bool isVerified;
  final bool canApplyForVerifiedBadge;
  final String entitlementTier;
  final String? applicationId;
  final String? fullLegalName;
  final String? documentType;
  final String? documentCountry;
  final String? rejectionReason;
  final String? requestedInfoMessage;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
}

class VerifiedProfileService {
  VerifiedProfileService._();
  static final VerifiedProfileService instance = VerifiedProfileService._();

  Future<IdentityVerificationStatusSnapshot> fetchStatus() async {
    final client = Supabase.instance.client;
    final res = await client.functions.invoke(
      'identity-verification',
      body: {'action': 'status'},
    );
    final data = res.data is Map
        ? Map<String, dynamic>.from(res.data as Map)
        : <String, dynamic>{};
    if (res.status >= 400) {
      throw StateError(
        data['error']?.toString() ?? 'Could not load verification status.',
      );
    }
    return IdentityVerificationStatusSnapshot.fromJson(data);
  }

  Future<Map<String, dynamic>> submitApplication({
    required String fullLegalName,
    required String documentType,
    required String documentCountry,
    required Uint8List selfieBytes,
    required Uint8List idDocumentBytes,
    required bool consentAccepted,
    String? applicantNote,
  }) async {
    if (!consentAccepted) {
      throw ArgumentError('Explicit verification consent is required.');
    }

    final selfieRef = await StorageMediaService.instance.uploadBinaryWithRetry(
      purpose: 'verification',
      bytes: selfieBytes,
      contentType: 'image/jpeg',
      idempotencyKey: const Uuid().v4(),
    );

    String? idDocRef;
    try {
      idDocRef = await StorageMediaService.instance.uploadBinaryWithRetry(
        purpose: 'verification',
        bytes: idDocumentBytes,
        contentType: 'image/jpeg',
        idempotencyKey: const Uuid().v4(),
      );

      final client = Supabase.instance.client;
      final res = await client.functions.invoke(
        'identity-verification',
        body: {
          'action': 'submit',
          'fullLegalName': fullLegalName.trim(),
          'documentType': documentType,
          'documentCountry': documentCountry.trim(),
          'selfieStorageRef': selfieRef,
          'idDocumentStorageRef': idDocRef,
          'consentAccepted': true,
          'consentVersion': 'vyom-verified-consent-v1',
          if (applicantNote != null && applicantNote.trim().isNotEmpty)
            'applicantNote': applicantNote.trim(),
        },
      );
      final data = res.data is Map
          ? Map<String, dynamic>.from(res.data as Map)
          : <String, dynamic>{};
      if (res.status >= 400) {
        throw StateError(
          data['error']?.toString() ?? 'Verification submission failed.',
        );
      }
      return data;
    } catch (_) {
      await StorageMediaService.instance.removeObjectQuietly(
        reference: selfieRef,
      );
      if (idDocRef != null) {
        await StorageMediaService.instance.removeObjectQuietly(
          reference: idDocRef,
        );
      }
      rethrow;
    }
  }

  Future<void> withdrawApplication(String applicationId) async {
    final client = Supabase.instance.client;
    final res = await client.functions.invoke(
      'identity-verification',
      body: {'action': 'withdraw', 'applicationId': applicationId},
    );
    final data = res.data is Map
        ? Map<String, dynamic>.from(res.data as Map)
        : <String, dynamic>{};
    if (res.status >= 400) {
      throw StateError(
        data['error']?.toString() ?? 'Could not withdraw application.',
      );
    }
  }
}
