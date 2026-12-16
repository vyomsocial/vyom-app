/// Consent record — GDPR/privacy consent tracking per purpose.
class ConsentRecord {
  final String id;
  final String userId;
  final String purpose;
  final bool consentStatus;
  final String noticeVersion;
  final DateTime createdAt;
  final DateTime? withdrawnAt;

  const ConsentRecord({
    required this.id,
    required this.userId,
    required this.purpose,
    required this.consentStatus,
    required this.noticeVersion,
    required this.createdAt,
    this.withdrawnAt,
  });

  factory ConsentRecord.fromJson(Map<String, dynamic> json) {
    return ConsentRecord(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      purpose: json['purpose'] as String,
      consentStatus: json['consent_status'] as bool,
      noticeVersion: json['notice_version'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      withdrawnAt: json['withdrawn_at'] != null
          ? DateTime.parse(json['withdrawn_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'purpose': purpose,
    'consent_status': consentStatus,
    'notice_version': noticeVersion,
    'created_at': createdAt.toIso8601String(),
    'withdrawn_at': withdrawnAt?.toIso8601String(),
  };

  ConsentRecord copyWith({
    String? id,
    String? userId,
    String? purpose,
    bool? consentStatus,
    String? noticeVersion,
    DateTime? createdAt,
    Object? withdrawnAt = _crSentinel,
  }) {
    return ConsentRecord(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      purpose: purpose ?? this.purpose,
      consentStatus: consentStatus ?? this.consentStatus,
      noticeVersion: noticeVersion ?? this.noticeVersion,
      createdAt: createdAt ?? this.createdAt,
      withdrawnAt: withdrawnAt == _crSentinel
          ? this.withdrawnAt
          : withdrawnAt as DateTime?,
    );
  }
}

const _crSentinel = Object();
