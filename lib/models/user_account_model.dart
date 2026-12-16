/// User account model — core auth identity record.
class UserAccount {
  final String id;
  final String? email;
  final String? phone;
  final String? username;

  /// 'email' or 'google'
  final String authProvider;

  /// 'pending_verification', 'active', or 'suspended'
  final String accountStatus;

  final DateTime createdAt;
  final DateTime updatedAt;

  const UserAccount({
    required this.id,
    this.email,
    this.phone,
    this.username,
    required this.authProvider,
    this.accountStatus = 'pending_verification',
    required this.createdAt,
    required this.updatedAt,
  });

  factory UserAccount.fromJson(Map<String, dynamic> json) {
    return UserAccount(
      id: json['id'] as String,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      username: json['username'] as String?,
      authProvider: json['auth_provider'] as String? ?? 'email',
      accountStatus:
          json['account_status'] as String? ?? 'pending_verification',
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'phone': phone,
    'username': username,
    'auth_provider': authProvider,
    'account_status': accountStatus,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  UserAccount copyWith({
    String? id,
    Object? email = _sentinel,
    Object? phone = _sentinel,
    Object? username = _sentinel,
    String? authProvider,
    String? accountStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserAccount(
      id: id ?? this.id,
      email: email == _sentinel ? this.email : email as String?,
      phone: phone == _sentinel ? this.phone : phone as String?,
      username: username == _sentinel ? this.username : username as String?,
      authProvider: authProvider ?? this.authProvider,
      accountStatus: accountStatus ?? this.accountStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

const _sentinel = Object();
