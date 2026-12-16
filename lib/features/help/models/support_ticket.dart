class SupportTicketCategory {
  const SupportTicketCategory({
    required this.value,
    required this.label,
    required this.description,
  });

  final String value;
  final String label;
  final String description;

  static const general = SupportTicketCategory(
    value: 'general',
    label: 'General help',
    description: 'Questions that do not fit another category.',
  );
  static const personalAccount = SupportTicketCategory(
    value: 'personal_account',
    label: 'Personal account',
    description: 'Profile, login, settings, or account access.',
  );
  static const creatorAccount = SupportTicketCategory(
    value: 'creator_account',
    label: 'Creator account',
    description: 'Creator profile, reach, or creator tools.',
  );
  static const accountClaim = SupportTicketCategory(
    value: 'account_claim',
    label: 'Claim an account',
    description: 'You believe an account belongs to you.',
  );
  static const childSafety = SupportTicketCategory(
    value: 'child_safety',
    label: 'Child safety',
    description: 'A safety concern involving someone under 18.',
  );
  static const privacy = SupportTicketCategory(
    value: 'privacy',
    label: 'Privacy & data',
    description: 'Data access, privacy, or deletion requests.',
  );
  static const billing = SupportTicketCategory(
    value: 'billing',
    label: 'Billing',
    description: 'A question about billing or memberships.',
  );
  static const technical = SupportTicketCategory(
    value: 'technical',
    label: 'Technical issue',
    description: 'A feature is not loading or working correctly.',
  );
  static const advertising = SupportTicketCategory(
    value: 'advertising',
    label: 'Advertising & partnerships',
    description: 'Campaigns, advertising, or business partnerships.',
  );
  static const accountLogin = SupportTicketCategory(
    value: 'account_login',
    label: 'Account & Login',
    description: 'Sign in, password reset, or account access.',
  );
  static const profileIssues = SupportTicketCategory(
    value: 'profile_issues',
    label: 'Profile Issues',
    description: 'Profile editing, photos, or visibility settings.',
  );
  static const paymentsSubscriptions = SupportTicketCategory(
    value: 'payments_subscriptions',
    label: 'Payments & Subscriptions',
    description: 'Billing, VIP membership, or Play Store purchases.',
  );
  static const chatMessaging = SupportTicketCategory(
    value: 'chat_messaging',
    label: 'Chat & Messaging',
    description: 'Messages, attachments, or delivery issues.',
  );
  static const voiceVideoCalling = SupportTicketCategory(
    value: 'voice_video_calling',
    label: 'Voice & Video Calling',
    description: 'Call connectivity, audio, or camera permissions.',
  );
  static const exploreDiscover = SupportTicketCategory(
    value: 'explore_discover',
    label: 'Explore & Discover',
    description: 'Feed, SoulMatch, or discovery recommendations.',
  );
  static const communities = SupportTicketCategory(
    value: 'communities',
    label: 'Communities',
    description: 'Circles, join requests, or Circle moderation.',
  );
  static const vibePosts = SupportTicketCategory(
    value: 'vibe_posts',
    label: 'Vibe & Posts',
    description: 'Vibe reels, uploads, or playback issues.',
  );
  static const privacySecurity = SupportTicketCategory(
    value: 'privacy_security',
    label: 'Privacy & Security',
    description: 'Data rights, blocking, or security concerns.',
  );
  static const reportProblem = SupportTicketCategory(
    value: 'report_problem',
    label: 'Report a Problem',
    description: 'Report abusive behavior or suspicious activity.',
  );
  static const other = SupportTicketCategory(
    value: 'other',
    label: 'Other',
    description: 'Something else you need help with.',
  );

  static const values = <SupportTicketCategory>[
    accountLogin,
    profileIssues,
    paymentsSubscriptions,
    chatMessaging,
    voiceVideoCalling,
    exploreDiscover,
    communities,
    vibePosts,
    privacySecurity,
    reportProblem,
    technical,
    childSafety,
    general,
    personalAccount,
    creatorAccount,
    accountClaim,
    privacy,
    billing,
    advertising,
    other,
  ];

  static SupportTicketCategory fromValue(String value) => values.firstWhere(
    (category) => category.value == value,
    orElse: () => other,
  );
}

class SupportTicketDraft {
  const SupportTicketDraft({
    required this.category,
    required this.accountContext,
    required this.ageBand,
    required this.subject,
    required this.message,
    this.priority = 'normal',
    this.attachmentUrls = const [],
  });

  final String category;
  final String accountContext;
  final String ageBand;
  final String subject;
  final String message;
  final String priority;
  final List<String> attachmentUrls;

  bool get requiresFastTrack =>
      priority == 'urgent' ||
      ageBand == 'under_18' ||
      category == SupportTicketCategory.childSafety.value;
}

class SupportTicket {
  const SupportTicket({
    required this.id,
    this.ticketNumber,
    required this.category,
    required this.accountContext,
    required this.ageBand,
    required this.subject,
    required this.message,
    required this.status,
    required this.priority,
    this.attachmentUrls = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? ticketNumber;
  final String category;
  final String accountContext;
  final String ageBand;
  final String subject;
  final String message;
  final String status;
  final String priority;
  final List<String> attachmentUrls;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get requiresFastTrack =>
      priority == 'urgent' ||
      ageBand == 'under_18' ||
      category == SupportTicketCategory.childSafety.value;

  factory SupportTicket.fromMap(Map<String, dynamic> map) {
    final rawAttachments = map['attachment_urls'];
    return SupportTicket(
      id: _requiredString(map, 'id'),
      ticketNumber: map['ticket_number']?.toString(),
      category: _requiredString(map, 'category'),
      accountContext: map['account_context']?.toString() ?? 'personal',
      ageBand: map['age_band']?.toString() ?? '18_plus',
      subject: _requiredString(map, 'subject'),
      message: _requiredString(map, 'message'),
      status: _requiredString(map, 'status'),
      priority: map['priority']?.toString() ?? 'normal',
      attachmentUrls: rawAttachments is List
          ? rawAttachments.map((e) => e.toString()).toList(growable: false)
          : const [],
      createdAt: DateTime.parse(_requiredString(map, 'created_at')),
      updatedAt: DateTime.parse(_requiredString(map, 'updated_at')),
    );
  }

  static String _requiredString(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String || value.isEmpty) {
      throw FormatException('Support ticket is missing $key.');
    }
    return value;
  }
}

class SupportTicketMessage {
  const SupportTicketMessage({
    required this.id,
    required this.senderType,
    required this.message,
    required this.createdAt,
  });

  final String id;
  final String senderType;
  final String message;
  final DateTime createdAt;

  factory SupportTicketMessage.fromMap(Map<String, dynamic> map) {
    return SupportTicketMessage(
      id: SupportTicket._requiredString(map, 'id'),
      senderType: SupportTicket._requiredString(map, 'sender_type'),
      message: SupportTicket._requiredString(map, 'message'),
      createdAt: DateTime.parse(
        SupportTicket._requiredString(map, 'created_at'),
      ),
    );
  }
}
